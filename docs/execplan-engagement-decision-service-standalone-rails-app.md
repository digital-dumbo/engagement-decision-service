# Engagement Decision Service Standalone Rails API App ExecPlan

This ExecPlan is a living document. It must be maintained in accordance with `/code_exec_plans.md`.

## Purpose / Big Picture

After this change, `engagement-decision-service` will stop being only a Rails-compatible Ruby component and become an independently runnable Rails API-only application. The result should support local boot, real HTTP endpoints, real logging, real ActiveRecord persistence, Redis-backed hot state, and Sidekiq-backed asynchronous processing.

The business purpose does not change: the service still captures user interaction events, builds short-window session context, evaluates engagement rules, persists notification candidates, and prepares Mixpanel dispatches. The engineering change is that the service will be runnable on its own with conventional Rails entrypoints rather than only through plain-Ruby harnesses and fake dependencies.

This matters because the current module cannot be brought up with `rails s`, cannot be tested with `curl`, and does not produce runtime logs through a real application container. Turning it into an API-only Rails app will make local verification, deployment, and future ownership much more practical.

## Progress

- [x] 2026-05-22 09:10Z Created this standalone-app conversion ExecPlan in `engagement-decision-service/docs`.
- [x] 2026-05-22 11:06Z Scaffolded the Rails API-only app shell inside `engagement-decision-service`, including `Gemfile`, `config.ru`, Rails config files, environment files, `database.yml`, `sidekiq.yml`, `bin/rails`, `bin/setup`, and placeholder Rails controllers for route boot.
- [x] 2026-05-22 11:18Z Wired the Rails routes/controllers to real JSON controller actions. `POST /api/v1/events` now uses `TrackEventService`, and the debug endpoints now return database-backed JSON responses.
- [x] 2026-05-22 12:05Z Validated the runtime adapters against a real Rails bundle on the local Homebrew Ruby toolchain. `bundle exec rails runner` and `bundle exec rails routes` now work.
- [x] 2026-05-22 14:40Z Brought up local PostgreSQL and Redis, fixed database configuration to use the local socket, created the standalone app databases, and ran all Rails migrations successfully.
- [x] 2026-05-22 15:05Z Started the standalone app with real Puma and verified `GET /health` and `POST /api/v1/events` over HTTP.
- [x] 2026-05-22 15:40Z Started Sidekiq locally and verified asynchronous `EvaluateRulesJob` and `PushNotificationJob` execution against the standalone app.
- [x] 2026-05-22 16:00Z Fixed Rails runtime issues uncovered by live traffic: route namespace resolution, `::Rails` constant lookup, ActiveJob-compatible job construction, `user.user_events` association wiring, and idempotent Mixpanel dispatch persistence.
- [x] 2026-05-22 16:20Z Verified both live notification paths end to end:
  - `repeat_salon_view_without_service_add`
  - `service_added_no_next`
- [x] 2026-05-22 16:35Z Added runnable local setup instructions and verified `rails s`, `sidekiq`, curl smoke tests, and debug endpoints through the standalone README.
- [x] 2026-05-22 16:45Z Added integration coverage for the `service_added_no_next` flow and tightened hot-state integration assertions.
- [x] 2026-05-22 17:05Z Added structured JSON logging for request ingestion, event persistence, rule evaluation, notification candidate creation, and Mixpanel dispatch batch processing.
- [x] 2026-05-22 17:20Z Added Rails-native boot and request tests covering app boot, event ingestion, session hot state, and both notification decision endpoints.
- [x] 2026-05-22 17:40Z Added a persisted external `event_id` column, backfilled existing rows, enforced uniqueness, and verified duplicate-ingest behavior end to end over HTTP.
- [x] 2026-05-22 18:05Z Added a shared structured-log trace envelope with request metadata, environment/pid/hostname fields, and correlation propagation assertions; re-verified the plain-Ruby and Rails-native suites.
- [x] 2026-05-22 18:30Z Added persisted `ingestion_attempts` auditing for accepted, duplicate, and failed HTTP ingest paths, exposed ingestion metadata in API responses, ran the new migration, and re-verified request behavior.
- [x] 2026-05-22 18:45Z Added a read-only `/api/v1/debug/ingestion-attempts` operator surface with event/correlation/session/status filters and verified it through Rails request tests.
- [x] 2026-05-22 19:00Z Added bearer-token auth to all `/api/v1/debug/*` endpoints, configured through `ANALYTICS_SERVICE_DEBUG_AUTH_TOKEN`, and verified both authorized and unauthorized request behavior.

## Surprises & Discoveries

- The current `engagement-decision-service` already contains Rails-flavored controllers, models, services, jobs, and migrations, but it does not contain the actual Rails application shell. There is no `Gemfile`, `config/application.rb`, `config.ru`, `config/routes.rb`, or `bin/rails`.
- The current route layer is still a plain Ruby route map in `app/services/.../routes/*.rb`, which is useful for translation parity but not sufficient for a runnable app.
- The current component has no real logger integration. There are no `Rails.logger` or stdout logging calls in the runtime path yet.
- The current tests rely heavily on fakes in `test/test_helper.rb`. That is good for unit speed, but a standalone app will also need boot-level and request-level verification.
- The repository root already uses Rails 6.0, PostgreSQL, Redis, Puma, and Sidekiq. Reusing those versions in the standalone app shell reduces version drift and avoids an unnecessary framework jump during the conversion.
- For the shell milestone, real Rails controllers were added as placeholders under `app/controllers/engagement_decision_service/rails/`. They intentionally return `501 not_implemented` until the next phase wires them to the existing services.
- The current debug controller uses ActiveRecord-backed reads directly for session hot state, session decisions, and dry-run Mixpanel processing. That is intentional for phase 2 so the HTTP layer can work before the real Redis runtime adapter is introduced.
- `UserEvent` now persists the external `event_id` from the request payload. Existing rows were backfilled from their legacy `evt_<id>` form during migration.
- The Redis repository code from the component layer can be reused almost directly in the standalone app. The main missing piece was a Rails runtime container that exposes a configured Redis client and wraps fallback behavior for HTTP controllers.
- A usable Ruby runtime was found in Homebrew instead: `/opt/homebrew/opt/ruby/bin/ruby` at `3.4.4`, with Bundler `2.6.9`.
- Rails 6.1 on Ruby 3.4 required explicit compatibility gems that older Rubies provided implicitly. The standalone app now includes `bigdecimal` and `mutex_m`, and `bin/rails` explicitly requires `logger`.
- PostgreSQL was installed but not healthy out of the box. The local service needed relinking, explicit shared-library symlinks under `/opt/homebrew/lib/postgresql@17` and `/opt/homebrew/share/postgresql@17`, and a fresh `initdb` under `/opt/homebrew/var/postgresql@17`.
- Redis was not initially present on `PATH`; installing `redis` through Homebrew and starting it with `brew services start redis` was sufficient.
- The standalone app’s initial Rails route config resolved controller names under `Api::V1` in a way that did not match the namespaced controllers. Fixing that required real `Api::V1::*Controller` wrappers and a flatter `config/routes.rb`.
- Unqualified `Rails.application` calls inside the `EngagementDecisionService` namespace were binding to `EngagementDecisionService::Rails` instead of the top-level Rails framework. The runtime code needed explicit `::Rails`.
- Custom `initialize` methods on job classes worked under the plain-Ruby harness but broke real ActiveJob/Sidekiq execution. The Rails-safe fix was to remove constructor injection and move dependency injection into `perform`.
- The rules engine expected `user.user_events`, but the standalone `User` model only exposed `engagement_decision_user_events`. That prevented real Rails event-history loading until the conventional `user_events` association was added.
- Mixpanel dispatch persistence needed to be idempotent under real reprocessing. Repeated `dispatch_key` inserts were causing `PG::UniqueViolation` until persistence switched to `find_or_initialize_by`.
- The hot-state debug endpoint behavior is time-sensitive. Earlier reads that returned empty `recent_window_events` were caused by reading after the 60-second window had elapsed rather than by a broken loader path.
- The live standalone HTTP path now short-circuits duplicate event ingestion by `event_id`, returns the existing event record, and skips re-enqueuing the rule-evaluation job.
- Structured logging now has a shared trace-envelope builder rather than ad hoc payload assembly at each call site. Runtime logs now consistently include `correlation_id`, `request_id`, request metadata where available, and event/job/dispatch identifiers.
- The API now persists every HTTP ingest attempt in `ingestion_attempts`, including duplicates and failure paths. Unknown-user failures must not persist the invalid foreign key; the attempted user id is stored in metadata instead.
- The standalone app now exposes a read-only ingestion-attempt debug endpoint so operators can inspect accepted, duplicate, and failed request history without direct SQL access.
- All debug/operator endpoints are now protected by a configurable bearer token instead of being open by default.

## Decision Log

- Decision: convert `engagement-decision-service` into a standalone Rails API-only app rather than a generic Rack wrapper. Rationale: the code is already shaped around Rails models, jobs, services, and migrations, so Rails API mode is the most natural operational shell. Date/Author: 2026-05-22 / Codex.
- Decision: preserve the existing Rails-native business flow as the preferred runtime path: `EventsController -> TrackEventService -> EvaluateRulesJob -> RulesEngine::Processor -> PushNotificationJob`. Rationale: that flow matches the desired Rails philosophy and should become the app’s primary runtime contract. Date/Author: 2026-05-22 / Codex.
- Decision: keep the existing plain-Ruby translation layers temporarily while the Rails app shell is introduced. Rationale: this lowers migration risk and allows parity checks before removing compatibility layers. Date/Author: 2026-05-22 / Codex.
- Decision: treat ActiveRecord as the durable event store and Redis as the hot-state store for last-ten events, recent windows, counters, and idle timers. Rationale: this matches the architecture already implemented in the component and aligns with the service’s short-window decisioning requirements. Date/Author: 2026-05-22 / Codex.
- Decision: use Sidekiq-compatible jobs for async rule evaluation and notification dispatch. Rationale: the user explicitly asked for Rails philosophy, and Sidekiq is the intended background processing model in that design. Date/Author: 2026-05-22 / Codex.

## Outcomes & Retrospective

This section will be updated at the end of each milestone. At creation time, the expected outcomes are:

- local app boot with `bin/rails server`
- Sidekiq job execution path wired through Rails
- request/response behavior accessible over real HTTP
- logs visible through Rails runtime output
- request specs and smoke tests covering the happy path

Milestone 1 retrospective:

- The standalone app now has the minimum Rails shell files required for conventional boot and route loading.
- The existing plain-Ruby component behavior was preserved; the fake-backed test suite still passes unchanged.
- This milestone intentionally stopped short of wiring the runtime controllers to the service layer, because that would mix shell creation with dependency/runtime integration and make rollback harder.

Milestone 2 retrospective:

- The standalone app now has real Rails controller actions and route targets instead of only route maps and placeholders.
- The primary ingestion endpoint is wired to the preferred Rails-native service path.
- The debug endpoints are callable at the controller level and return JSON from ActiveRecord-backed reads, which is enough to validate route shape before Redis runtime wiring lands.
- Sidekiq and runtime logging are still not fully integrated, so this is a usable HTTP/controller layer but not yet a complete local app runtime.

Milestone 3 partial retrospective:

- The standalone app now has a real runtime adapter layer under `app/services/engagement_decision_service/runtime/`.
- Redis-backed session-state updates are now invoked from the primary ingestion flow when Rails runtime config is available.
- The debug hot-state endpoint now prefers Redis-backed session state and falls back to ActiveRecord when Redis is empty or incomplete.
- Mixpanel dispatch processing has been moved behind a runtime service, but full end-to-end runtime verification still depends on installing the module bundle and booting Rails.
- The last code-side boot risk was load order for `ApplicationRecord` and `ApplicationJob`; that is now fixed in `config/application.rb` so namespaced models/jobs resolve correctly under Rails.
- The Rails shell now boots for real on Homebrew Ruby 3.4 after adding Ruby 3.4 compatibility gems and an explicit `logger` require.

Milestone 3 completion retrospective:

- The standalone app is now running locally against real PostgreSQL, Redis, Puma, and Sidekiq.
- The full Rails-native async path is working:
  - `POST /api/v1/events`
  - `EvaluateRulesJob`
  - `RulesEngine::Processor`
  - `PushNotificationJob`
- Both implemented notification rules have been verified live through HTTP requests and the debug endpoints:
  - `repeat_salon_view_without_service_add`
  - `service_added_no_next`
- Local setup instructions are now documented in the module README and have been exercised against the current machine.
- The most important remaining gaps are no longer bring-up blockers; they are hardening tasks:
  - operational follow-ups such as log shipping, metrics, and dashboarding once this standalone app is deployed outside local development
  - stronger auth strategy than a single shared bearer token if multi-operator or environment-segmented access is required

## Context and Orientation

The existing code already provides most domain behavior, but it is spread across a component-oriented structure built for translation parity with the Rust service. The relevant existing pieces are:

- runtime namespace loader: `/engagement-decision-service/lib/engagement_decision_service.rb`
- Rails-native service path:
  - `/engagement-decision-service/app/services/engagement_decision_service/track_event_service.rb`
  - `/engagement-decision-service/app/services/engagement_decision_service/rules_engine/context.rb`
  - `/engagement-decision-service/app/services/engagement_decision_service/rules_engine/processor.rb`
  - `/engagement-decision-service/app/services/engagement_decision_service/rules_engine/rule_registry.rb`
- jobs:
  - `/engagement-decision-service/app/jobs/engagement_decision_service/evaluate_rules_job.rb`
  - `/engagement-decision-service/app/jobs/engagement_decision_service/push_notification_job.rb`
  - `/engagement-decision-service/app/jobs/engagement_decision_service/process_mixpanel_dispatches_job.rb`
- models:
  - `/engagement-decision-service/app/models/engagement_decision_service/user_event.rb`
  - `/engagement-decision-service/app/models/engagement_decision_service/notification_log.rb`
  - `/engagement-decision-service/app/models/engagement_decision_service/rule_evaluation.rb`
  - `/engagement-decision-service/app/models/engagement_decision_service/notification_candidate.rb`
  - `/engagement-decision-service/app/models/engagement_decision_service/mixpanel_dispatch.rb`
- migrations:
  - `/engagement-decision-service/db/migrate/*.rb`

What is missing for standalone runtime is the Rails app shell:

- `Gemfile`
- `config/application.rb`
- `config/environment.rb`
- `config/routes.rb`
- `config.ru`
- `Rakefile`
- `bin/rails`
- `config/database.yml`
- `config/sidekiq.yml`
- initializers for Redis, Sidekiq, logging, and service configuration

The service also still carries translation-oriented compatibility layers such as route maps and a storage facade. Those can coexist temporarily, but the standalone app should prefer real Rails runtime entrypoints and dependency wiring.

## Plan of Work

### Phase 1: Create the Rails application shell

Create the minimum files required for `engagement-decision-service` to boot as a Rails API-only app. This includes the Gemfile, config files, Rakefile, `config.ru`, and bin scripts.

### Phase 2: Mount the existing Rails-native business flow

Wire real Rails routes to the preferred controller and service path. The standalone app should use:

- `Api::V1::EventsController`
- `TrackEventService`
- `EvaluateRulesJob`
- `RulesEngine::Processor`
- `PushNotificationJob`

The existing route-map helper files should no longer be treated as the primary runtime router once `config/routes.rb` is in place.

### Phase 3: Replace plain boot assumptions with real runtime adapters

Add real runtime configuration for:

- PostgreSQL via ActiveRecord
- Redis via the `redis` gem
- Sidekiq job processing
- logging and environment settings

This phase should introduce any missing adapter objects needed to translate the current repository/storage behavior into runtime Rails dependencies.

### Phase 4: Add logs and runtime observability

Add structured logs at the important boundaries:

- request received
- event persisted
- duplicate event detected
- Redis hot-state updated
- rule matched / skipped / cooled down
- notification candidate created
- Mixpanel dispatch persisted / processed

These logs should be visible when running the app locally.

### Phase 5: Add request and app boot tests

Keep the fast fake-backed tests, but add Rails app-level verification:

- app boot test
- request specs for `POST /api/v1/events`
- request specs for the debug endpoints if they remain exposed
- job tests for rule evaluation and push dispatch

### Phase 6: Local runbook and smoke verification

Document the exact local setup commands and verify:

- `bundle install`
- database creation and migration
- `bin/rails server`
- `bundle exec sidekiq`
- endpoint calls through `curl`
- visible logs and persisted records

## Concrete Steps

1. Add the Rails API-only app shell files under `engagement-decision-service/`.
2. Add a `Gemfile` with the minimum runtime dependencies for Rails, PostgreSQL, Redis, Sidekiq, and test support.
3. Add `config/application.rb`, `config/environment.rb`, and `config.ru`.
4. Add `config/routes.rb` and map the real HTTP endpoints.
5. Re-home or wrap the existing controllers so they behave like normal Rails controllers with request params and JSON responses.
6. Wire ActiveRecord models and migrations to the standalone app database configuration.
7. Add Redis and Sidekiq initializers.
8. Connect `TrackEventService` and the jobs to real Rails runtime defaults.
9. Add structured logging to the runtime path.
10. Add request tests and app boot tests.
11. Verify local boot and endpoint execution.
12. Only after the standalone app works should any compatibility layers be reduced or removed.

## Validation and Acceptance

The standalone conversion is acceptable when all of the following are true:

1. `engagement-decision-service` boots as a standalone Rails API-only app.
2. A developer can start it locally with standard Rails commands from the module directory.
3. `POST /api/v1/events` accepts an event and returns a real HTTP response.
4. The service persists runtime data through PostgreSQL and updates hot state in Redis.
5. Sidekiq jobs can be run locally and process rule evaluation and push-dispatch work.
6. Runtime logs show the ingestion and decisioning flow clearly enough for local debugging.
7. Tests cover app boot, at least one request path, and the main job flow.
8. The service still preserves the current rule behavior for:
   - `repeat_salon_view_without_service_add`
   - `service_added_no_next`

Validation commands are expected to include, at minimum:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service/engagement-decision-service
bundle install
bin/rails db:create db:migrate
bin/rails test
bin/rails server
bundle exec sidekiq
```

And smoke requests such as:

```bash
curl -X POST http://localhost:3000/api/v1/events \
  -H "Content-Type: application/json" \
  -d '{"event_type":"salon_detail_viewed","properties":{"session_id":"session-1","salon_id":"salon-1"}}'
```

Validation completed for this milestone:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service
ruby -c engagement-decision-service/config/application.rb
ruby -c engagement-decision-service/config/environment.rb
ruby -c engagement-decision-service/config/routes.rb
ruby -c engagement-decision-service/app/controllers/application_controller.rb
ruby -c engagement-decision-service/app/controllers/engagement_decision_service/rails/health_controller.rb
ruby -c engagement-decision-service/app/controllers/engagement_decision_service/rails/events_controller.rb
ruby -c engagement-decision-service/app/controllers/engagement_decision_service/rails/debug_controller.rb
ruby -I engagement-decision-service/lib engagement-decision-service/test/run_all.rb
```

Observed results:

- shell files passed syntax checks
- existing Ruby suite still passed: `28 runs, 75 assertions, 0 failures, 0 errors, 0 skips`
- full Rails boot was not attempted yet because the module-level bundle has not been installed in this environment

Additional validation completed for the controller-wiring milestone:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service
ruby -c engagement-decision-service/app/models/application_record.rb
ruby -c engagement-decision-service/app/jobs/application_job.rb
ruby -c engagement-decision-service/app/models/user.rb
ruby -c engagement-decision-service/app/jobs/engagement_decision_service/base_job.rb
ruby -c engagement-decision-service/app/jobs/engagement_decision_service/evaluate_rules_job.rb
ruby -c engagement-decision-service/app/jobs/engagement_decision_service/push_notification_job.rb
ruby -c engagement-decision-service/app/jobs/engagement_decision_service/process_mixpanel_dispatches_job.rb
ruby -c engagement-decision-service/app/models/engagement_decision_service/user_event.rb
ruby -c engagement-decision-service/app/models/engagement_decision_service/notification_log.rb
ruby -c engagement-decision-service/app/models/engagement_decision_service/rule_evaluation.rb
ruby -c engagement-decision-service/app/models/engagement_decision_service/notification_candidate.rb
ruby -c engagement-decision-service/app/models/engagement_decision_service/mixpanel_dispatch.rb
ruby -c engagement-decision-service/app/controllers/engagement_decision_service/rails/events_controller.rb
ruby -c engagement-decision-service/app/controllers/engagement_decision_service/rails/debug_controller.rb
ruby -I engagement-decision-service/lib engagement-decision-service/test/run_all.rb
```

Additional validation completed for the runtime-adapter milestone:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service
ruby -c engagement-decision-service/app/services/engagement_decision_service/runtime/app_runtime.rb
ruby -c engagement-decision-service/app/services/engagement_decision_service/runtime/session_state_runtime_service.rb
ruby -c engagement-decision-service/app/services/engagement_decision_service/runtime/session_hot_state_loader.rb
ruby -c engagement-decision-service/app/services/engagement_decision_service/runtime/mixpanel_dispatch_runtime_service.rb
ruby -c engagement-decision-service/app/services/engagement_decision_service/runtime/mixpanel_payload_builder.rb
ruby -c engagement-decision-service/config/initializers/engagement_decision_service.rb
ruby -I engagement-decision-service/lib -e 'require "engagement_decision_service"; puts :ok'
ruby -I engagement-decision-service/lib engagement-decision-service/test/run_all.rb
```

Environment validation attempted:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service
ruby -v
bundle -v
```

Observed environment blocker:

- Ruby available locally: `2.6.10`
- module target Ruby: `3.1.1`
- `bundle` failed because Bundler `2.3.7` is not installed for the available system Ruby
- no local `rbenv`, `asdf`, `chruby`, or separate `ruby3.1` executable was found

Updated runtime validation completed:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service/engagement-decision-service
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle install
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails runner 'puts :boot_ok'
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails routes
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails db:create
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails db:migrate
```

Observed results:

- `bundle install` succeeded with the Homebrew Ruby toolchain
- Rails boot succeeded: `boot_ok`
- Rails routes loaded successfully
- `db:create` and `db:migrate` succeeded after local PostgreSQL setup and database configuration updates

Local infrastructure validation completed:

```bash
brew services start postgresql@17
brew services start redis
PATH=/opt/homebrew/opt/postgresql@17/bin:$PATH psql -d postgres -c 'select current_user, current_database();'
PATH=/opt/homebrew/opt/redis/bin:$PATH redis-cli ping
```

Observed results:

- PostgreSQL responds locally and the standalone databases were created successfully
- Redis responds with `PONG`

Standalone runtime validation completed:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service/engagement-decision-service
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails server -b 127.0.0.1 -p 3001
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec sidekiq -C config/sidekiq.yml
curl -sS http://127.0.0.1:3001/health
curl -sS -X POST http://127.0.0.1:3001/api/v1/events -H 'Content-Type: application/json' -d '{"user_id":1,"event_type":"salon_detail_viewed","properties":{"event_id":"evt-local-a1","session_id":"session-repeat-1","salon_id":"salon-repeat-1","platform":"ios","screen_name":"salon_detail"}}'
curl -sS -X POST http://127.0.0.1:3001/api/v1/events -H 'Content-Type: application/json' -d '{"user_id":1,"event_type":"salon_detail_viewed","properties":{"event_id":"evt-local-a2","session_id":"session-repeat-1","salon_id":"salon-repeat-1","platform":"ios","screen_name":"salon_detail"}}'
curl -sS http://127.0.0.1:3001/api/v1/debug/session-decisions/session-repeat-1
curl -sS -X POST http://127.0.0.1:3001/api/v1/events -H 'Content-Type: application/json' -d '{"user_id":1,"event_type":"service_added","properties":{"event_id":"evt-local-b1","session_id":"session-service-1","salon_id":"salon-service-1","service_id":"service-1","platform":"ios","screen_name":"salon_detail","cart_value":299}}'
curl -sS http://127.0.0.1:3001/api/v1/debug/session-decisions/session-service-1
```

Observed results:

- `GET /health` returned `{"status":"ok","service":"engagement-decision-service"}`
- `POST /api/v1/events` returned `201 Created` and persisted events
- Sidekiq consumed `EvaluateRulesJob` and `PushNotificationJob`
- `repeat_salon_view_without_service_add` persisted both a `rule_evaluation` and a `notification_candidate`
- `service_added_no_next` persisted both a `rule_evaluation` and a `notification_candidate`

Updated standalone module test validation completed:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service/engagement-decision-service
PATH=/opt/homebrew/opt/ruby/bin:$PATH ruby -I lib test/run_all.rb
```

Observed results:

- `29 runs, 81 assertions, 0 failures, 0 errors, 0 skips`

Rails-native standalone app test validation completed:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service/engagement-decision-service
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails test test/rails/boot_test.rb test/requests/events_request_test.rb test/requests/debug_request_test.rb
```

Observed results:

- `8 runs, 31 assertions, 0 failures, 0 errors, 0 skips`

Runtime-fidelity validation completed:

```bash
cd /Users/ab000111/Downloads/app-dazzle/api-service/engagement-decision-service
PATH=/opt/homebrew/opt/ruby/bin:$PATH bundle exec rails db:migrate
curl -sS -X POST http://127.0.0.1:3001/api/v1/events -H 'Content-Type: application/json' -d '{"user_id":1,"event_type":"salon_detail_viewed","properties":{"event_id":"evt-live-dup-2","session_id":"session-live-dup-2","salon_id":"salon-live-dup-2","platform":"ios","screen_name":"salon_detail"}}'
curl -sS -X POST http://127.0.0.1:3001/api/v1/events -H 'Content-Type: application/json' -d '{"user_id":1,"event_type":"salon_detail_viewed","properties":{"event_id":"evt-live-dup-2","session_id":"session-live-dup-2","salon_id":"salon-live-dup-2","platform":"ios","screen_name":"salon_detail"}}'
```

Observed results:

- migration added the persisted `event_id` column and unique index successfully
- first request returned `status = ok`
- second request returned `status = duplicate`
- both responses referenced the same persisted event row id

## Idempotence and Recovery

This conversion will span multiple steps and should remain restartable.

- If the Rails shell is only partially added, the module should still keep its existing plain-Ruby tests runnable where possible.
- If request boot works before Sidekiq is wired, the jobs should fail clearly rather than silently.
- If ActiveRecord integration is not yet complete, do not remove the existing fake-backed tests.
- If real Redis integration is incomplete, the app should either disable hot-state-dependent endpoints behind clear runtime errors or use isolated adapter boundaries until complete.
- Every milestone must update the `Progress`, `Surprises & Discoveries`, and `Outcomes & Retrospective` sections before stopping.

## Artifacts and Notes

Primary documents relevant to this work:

- `/code_exec_plans.md`
- `/engagement-decision-service/docs/engagement-decision-service-technical-architecture.md`
- `/docs/execplan-engagement-decision-service.md`

Expected new artifacts:

- standalone Rails app shell files
- updated README with local boot instructions
- request-level tests
- runtime configuration examples for local development

## Interfaces and Dependencies

The standalone app must explicitly fit into the repository’s broader architecture:

- **Rails API**: this service becomes its own Rails API-only app, separate from the host monolith.
- **PostgreSQL**: durable persistence for `user_events`, `notification_logs`, `rule_evaluations`, `notification_candidates`, and `mixpanel_dispatches`.
- **Redis**: short-lived hot state for session windows, last-ten buffers, counters, and idle timers.
- **Sidekiq**: background processing for rule evaluation, push notification dispatch, and Mixpanel dispatch processing.
- **Notification Flow**: the app should either dispatch directly through a push service or continue persisting notification candidates for downstream delivery, depending on the chosen runtime boundary.
- **Deployment Model**: the app should be runnable locally first, then structured so it can be containerized or deployed as an independent service later.

External dependencies likely required:

- Rails
- pg
- redis
- sidekiq
- puma
- activesupport / activerecord

Internal code paths that should remain the main business logic source during conversion:

- `TrackEventService`
- `RulesEngine::Context`
- `RulesEngine::Processor`
- `RulesEngine::RuleRegistry`
- `EvaluateRulesJob`
- `PushNotificationJob`
