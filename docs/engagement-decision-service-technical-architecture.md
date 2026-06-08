# Engagement Decision Service Technical Architecture

## Purpose

This document describes the current technical architecture for `engagement-decision-service`, the main runtime components involved, and the event-to-notification flow at progressively deeper levels.

It covers:

- high-level components
- basic end-to-end flow
- high-level sequence flow
- low-level notification decision sequences for the currently implemented rules
- detailed event capture, state loading, rule evaluation, and Mixpanel dispatch flow

## Scope

This architecture reflects the current Ruby translation in `engagement-decision-service`:

- interaction event ingestion
- durable raw event persistence through PostgreSQL-backed repositories
- Redis hot session state for recent windows and counters
- deterministic rule evaluation
- notification candidate persistence
- Mixpanel dispatch payload persistence and processing

## High-Level Components

- **Client App**: mobile or web client sending interaction events.
- **Public Controller**: Ruby/Rails-style entrypoint for health and event ingestion.
- **Debug Controller**: internal debugging entrypoint for session state, decision history, and Mixpanel dispatch processing.
- **Event Ingestion Service**: thin adapter from controller layer to application orchestrator.
- **Event Ingestion Orchestrator**: central application workflow coordinator.
- **Storage Facade**: thin storage boundary aggregating backend-specific repositories.
- **PostgreSQL Repositories**: durable storage for events, rule evaluations, notification candidates, and Mixpanel dispatch records.
- **Redis Session State Repository**: hot in-memory state for last-ten events, one-minute window, counters, and idle timers.
- **Rule Evaluators**: deterministic notification rules.
- **Mixpanel Dispatch Service**: processes pending Mixpanel dispatch records.
- **Notification Consumer**: downstream Rails or worker-based notification delivery path consuming notification candidates.

## High-Level Component View

```mermaid
flowchart LR
    Client["Client App"] --> Public["Public Controller"]
    Public --> IngestSvc["Event Ingestion Service"]
    IngestSvc --> Orchestrator["Event Ingestion Orchestrator"]

    Orchestrator --> Storage["Storage Facade"]
    Storage --> PgRepos["PostgreSQL Repositories"]
    Storage --> RedisRepo["Redis Session State Repository"]

    Orchestrator --> Rules["Rule Evaluators"]
    Orchestrator --> MixpanelOutbox["Mixpanel Dispatch Persistence"]
    Orchestrator --> NotificationOutbox["Notification Candidate Persistence"]

    MixpanelOutbox --> MixpanelWorker["Mixpanel Dispatch Service"]
    MixpanelWorker --> Mixpanel["Mixpanel"]

    NotificationOutbox --> NotificationConsumer["Rails / Push Delivery Consumer"]
```

## Basic Flow

1. The client sends a user interaction event to the public ingestion entrypoint.
2. The service persists the raw event in PostgreSQL with idempotency by `event_id`.
3. If the event is new, the service updates Redis hot state for that `user_id + session_id`.
4. The service loads session context from Redis, with PostgreSQL fallback when Redis state is missing.
5. The rule engine evaluates the current event against the recent session window.
6. Rule evaluations are persisted in PostgreSQL.
7. Matching rules create notification candidates in PostgreSQL.
8. A normalized Mixpanel dispatch payload is built and persisted in PostgreSQL.
9. A separate dispatch service later sends pending Mixpanel payloads.

## High-Level End-to-End Sequence

```mermaid
sequenceDiagram
    participant Client as Client App
    participant Public as Public Controller
    participant Ingest as Event Ingestion Service
    participant Orch as Event Ingestion Orchestrator
    participant Store as Storage Facade
    participant PG as PostgreSQL
    participant Redis as Redis
    participant Rules as Rule Evaluators
    participant MPQ as Mixpanel Dispatch Store
    participant NC as Notification Candidate Store

    Client->>Public: ingest_event(payload)
    Public->>Ingest: ingest(event)
    Ingest->>Orch: ingest(event)
    Orch->>Store: persist_interaction_event(event)
    Store->>PG: insert interaction_event (idempotent)
    alt accepted event
        Store->>Redis: update last10, window, counters, idle timer
        Orch->>Store: load_session_hot_state(user_id, session_id)
        Store->>Redis: load hot state
        alt redis miss or incomplete
            Store->>PG: rebuild hot state from raw events
        end
        Orch->>Rules: evaluate(event, hot_state)
        Rules-->>Orch: rule evaluations
        Orch->>PG: persist rule_evaluations
        Orch->>NC: persist notification_candidates for matched rules
        Orch->>MPQ: persist mixpanel_dispatch
    else duplicate event
        Store-->>Orch: existing ingestion_id
    end
    Orch-->>Ingest: ingestion result
    Ingest-->>Public: accepted/duplicate response
    Public-->>Client: response
```

## Low-Level Notification Sequence: Repeat Salon View Without Service Add

### Trigger Summary

- event type: `salon_detail_viewed`
- same salon viewed repeatedly in the active recent window
- no `service_added` for that salon in the recent window

```mermaid
sequenceDiagram
    participant Client as Client App
    participant Public as Public Controller
    participant Orch as Ingestion Orchestrator
    participant PGEvents as PG Interaction Events Repository
    participant RedisState as Redis Session State Repository
    participant Rule as RepeatSalonViewWithoutServiceAddRule
    participant PGEvals as PG Rule Evaluations Repository
    participant PGCandidates as PG Notification Candidates Repository
    participant PGDispatch as PG Mixpanel Dispatch Repository

    Client->>Public: salon_detail_viewed(event_id, salon_id, session_id)
    Public->>Orch: ingest(event)
    Orch->>PGEvents: persist_raw_event(event)
    PGEvents-->>Orch: accepted(ingestion_id)
    Orch->>RedisState: update_all(event, session_state_mutation)
    Orch->>RedisState: load_session_hot_state(user_id, session_id)
    RedisState-->>Orch: recent_window_events + last_ten_events
    Orch->>Rule: evaluate(event, hot_state, ingestion_id)
    Note over Rule: Count salon_detail_viewed for target salon<br/>Count service_added for same salon<br/>Match when views >= 2 and added == 0
    Rule-->>Orch: RuleEvaluationRecord
    Orch->>PGEvals: persist(evaluation)
    alt matched
        Orch->>PGCandidates: persist(notification_candidate)
    end
    Orch->>PGDispatch: persist(mixpanel_dispatch)
    Orch-->>Public: accepted response
```

## Low-Level Notification Sequence: Service Added But No Next Step

### Trigger Summary

- event type: `service_added`
- at least one service has been added in the recent window
- no progress event such as `proceed_to_next_clicked`, `slot_selected`, `booking_confirmed`, or `appointment_confirmed`

```mermaid
sequenceDiagram
    participant Client as Client App
    participant Public as Public Controller
    participant Orch as Ingestion Orchestrator
    participant PGEvents as PG Interaction Events Repository
    participant RedisState as Redis Session State Repository
    participant Rule as ServiceAddedNoNextRule
    participant PGEvals as PG Rule Evaluations Repository
    participant PGCandidates as PG Notification Candidates Repository
    participant PGDispatch as PG Mixpanel Dispatch Repository

    Client->>Public: service_added(event_id, service_id, cart_value, session_id)
    Public->>Orch: ingest(event)
    Orch->>PGEvents: persist_raw_event(event)
    PGEvents-->>Orch: accepted(ingestion_id)
    Orch->>RedisState: update_all(event, session_state_mutation)
    Note over RedisState: update last10<br/>update 1-minute window<br/>increment counters<br/>set idle timer for service_added_no_next
    Orch->>RedisState: load_session_hot_state(user_id, session_id)
    RedisState-->>Orch: recent_window_events + last_ten_events
    Orch->>Rule: evaluate(event, hot_state, ingestion_id)
    Note over Rule: Count service_added events<br/>Count progress events<br/>Match when added >= 1 and progress == 0
    Rule-->>Orch: RuleEvaluationRecord
    Orch->>PGEvals: persist(evaluation)
    alt matched
        Orch->>PGCandidates: persist(notification_candidate)
    end
    Orch->>PGDispatch: persist(mixpanel_dispatch)
    Orch-->>Public: accepted response
```

## Detailed Event Capture and Decisioning Sequence

This is the most detailed runtime sequence for a single event capture request, including idempotency, Redis loading, PostgreSQL fallback, rule evaluation, notification persistence, and Mixpanel persistence.

```mermaid
sequenceDiagram
    participant Client as Client App
    participant Public as Public Controller
    participant Service as Event Ingestion Service
    participant Orch as Event Ingestion Orchestrator
    participant State as RedisSessionStateMutation
    participant Store as Storage Facade
    participant PGEvents as PG Interaction Events Repository
    participant RedisRepo as Redis Session State Repository
    participant PGEvals as PG Rule Evaluations Repository
    participant PGCandidates as PG Notification Candidates Repository
    participant PGDispatch as PG Mixpanel Dispatch Repository
    participant Rule1 as Repeat Salon Rule
    participant Rule2 as Service Added Rule

    Client->>Public: ingest_event(payload)
    Public->>Service: ingest(event)
    Service->>Orch: ingest(event)
    Orch->>State: from_event(event)
    State-->>Orch: session_state_mutation

    Orch->>Store: persist_interaction_event(event, state_mutation)
    Store->>PGEvents: persist_raw_event(event)

    alt event already exists
        PGEvents-->>Store: duplicate(existing_ingestion_id)
        Store-->>Orch: duplicate
        Orch-->>Service: duplicate
        Service-->>Public: duplicate response
    else accepted
        PGEvents-->>Store: accepted(ingestion_id)
        Store->>RedisRepo: update_all(event, state_mutation)
        Note over RedisRepo: write session_last10 list<br/>write session_window sorted set<br/>write session counters hash<br/>write idle timer key
        Store-->>Orch: accepted

        Orch->>Store: load_session_hot_state(user_id, session_id)
        Store->>RedisRepo: load_session_hot_state(user_id, session_id)

        alt redis complete
            RedisRepo-->>Store: hot state
        else redis missing or incomplete
            RedisRepo-->>Store: partial/empty state
            Store->>PGEvents: load_session_hot_state(user_id, session_id)
            PGEvents-->>Store: rebuilt hot state
        end

        Store-->>Orch: hot_state

        Orch->>Rule1: evaluate(event, hot_state, ingestion_id)
        Rule1-->>Orch: rule_evaluation_1
        Orch->>PGEvals: persist(rule_evaluation_1)
        alt rule_1 matched
            Orch->>PGCandidates: persist(notification_candidate_1)
        end

        Orch->>Rule2: evaluate(event, hot_state, ingestion_id)
        Rule2-->>Orch: rule_evaluation_2
        Orch->>PGEvals: persist(rule_evaluation_2)
        alt rule_2 matched
            Orch->>PGCandidates: persist(notification_candidate_2)
        end

        Orch->>Store: build_mixpanel_dispatch(event, ingestion_id, hot_state, evaluations)
        Store-->>Orch: MixpanelDispatchRecord
        Orch->>PGDispatch: persist(mixpanel_dispatch)

        Orch-->>Service: accepted
        Service-->>Public: accepted response
    end

    Public-->>Client: response
```

## Mixpanel Dispatch Processing Flow

This is not part of synchronous event acceptance, but it is part of the overall analytics pipeline.

```mermaid
sequenceDiagram
    participant Debug as Debug Controller or Scheduler
    participant Worker as Mixpanel Dispatch Service
    participant Store as Storage Facade
    participant PGDispatch as PG Mixpanel Dispatch Repository
    participant Mixpanel as Mixpanel API

    Debug->>Worker: process_pending(limit)
    Worker->>PGDispatch: load_pending(limit)
    PGDispatch-->>Worker: pending dispatches

    loop each dispatch
        alt dry run
            Worker->>PGDispatch: mark_sent(dispatch_key)
        else live send
            Worker->>Mixpanel: send payload
            alt success
                Worker->>PGDispatch: mark_sent(dispatch_key)
            else failure
                Worker->>PGDispatch: mark_failed(dispatch_key, error)
            end
        end
    end
```

## Storage Responsibilities Summary

### PostgreSQL

- authoritative raw event storage
- idempotent event acceptance by `event_id`
- persisted rule evaluations
- persisted notification candidates
- persisted Mixpanel dispatch records
- fallback source for session reconstruction when Redis is missing

### Redis

- last-ten events buffer
- one-minute session event window
- event counters
- idle timers for timer-oriented decision support

## Current Notification Decision Boundaries

- the Ruby module decides whether a notification candidate should be created
- the Ruby module does not directly send push notifications in the current design
- downstream delivery remains outside the immediate ingestion path

## Suggested Future Extensions

- add environment-aware config provider selection for local vs AWS
- replace fakes with real database/redis adapters behind the same boundaries
- add authenticated internal/debug route boundary
- add scheduled Mixpanel dispatch processing instead of debug-triggered processing
- add more rule modules without changing orchestrator structure
