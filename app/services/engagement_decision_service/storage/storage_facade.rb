module EngagementDecisionService
  module Storage
    class StorageFacade
      attr_reader :postgres_url, :redis_url, :redis_keys

      def initialize(config:, postgres_backend:, redis_backend:)
        @postgres_url = config.postgres_url
        @redis_url = config.redis_url
        @redis_keys = EngagementDecisionService::RedisKeySpace.new(config.redis_key_prefix)
        @postgres = postgres_backend
        @redis = redis_backend
      end

      def ping
        postgres.ping
        redis.ping
        true
      end

      def persist_interaction_event(event, state_mutation)
        record = postgres.interaction_event_repository.persist_raw_event(event)
        if record.status == EngagementDecisionService::Domain::IngestionStatus::ACCEPTED
          redis.session_state_repository.update_all(event, state_mutation)
        end
        record
      end

      def load_session_hot_state(user_id, session_id)
        hot_state = redis.session_state_repository.load_session_hot_state(user_id, session_id)
        if hot_state.last_ten_events.empty? || hot_state.recent_window_events.empty?
          return postgres.interaction_event_repository.load_session_hot_state(user_id, session_id)
        end

        hot_state
      end

      def persist_rule_evaluation(evaluation)
        postgres.rule_evaluation_repository.persist(evaluation)
      end

      def persist_notification_candidate(candidate)
        postgres.notification_candidate_repository.persist(candidate)
      end

      def build_mixpanel_dispatch(event, ingestion_id, hot_state, evaluations)
        EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
          ingestion_id: ingestion_id,
          dispatch_key: "mixpanel:#{ingestion_id}",
          payload: {
            event: "analytics_service_event",
            properties: {
              distinct_id: event.user_id,
              "$insert_id": event.event_id,
              ingestion_id: ingestion_id,
              event_name: event.event_name,
              occurred_at: event.occurred_at.iso8601,
              session_id: event.session_id,
              platform: event.platform,
              screen_name: event.screen_name,
              salon_id: event.salon_id,
              service_id: event.service_id,
              properties: event.properties,
              last_ten_event_count: hot_state.last_ten_events.length,
              recent_window_event_count: hot_state.recent_window_events.length,
              matched_rules: evaluations.select(&:matched).map(&:rule_id),
              rule_evaluations: evaluations.map do |evaluation|
                {
                  rule_id: evaluation.rule_id,
                  matched: evaluation.matched,
                  decision_trace: evaluation.decision_trace
                }
              end
            }
          }
        )
      end

      def persist_mixpanel_dispatch(dispatch)
        postgres.mixpanel_dispatch_repository.persist(dispatch)
      end

      def load_pending_mixpanel_dispatches(limit)
        postgres.mixpanel_dispatch_repository.load_pending(limit)
      end

      def mark_mixpanel_dispatch_sent(dispatch_key)
        postgres.mixpanel_dispatch_repository.mark_sent(dispatch_key)
      end

      def mark_mixpanel_dispatch_failed(dispatch_key, error_message)
        postgres.mixpanel_dispatch_repository.mark_failed(dispatch_key, error_message)
      end

      def load_session_decision_debug_view(session_id)
        EngagementDecisionService::Api::SessionDecisionDebugView.new(
          session_id: session_id,
          rule_evaluations: postgres.rule_evaluation_repository.load_by_session(session_id),
          notification_candidates: postgres.notification_candidate_repository.load_by_session(session_id)
        )
      end

      private

      attr_reader :postgres, :redis
    end
  end
end
