module EngagementDecisionService
  module Runtime
    class MixpanelPayloadBuilder
      def call(event, ingestion_id, hot_state, evaluations)
        EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
          ingestion_id: ingestion_id,
          dispatch_key: "mixpanel:#{ingestion_id}",
          payload: {
            event: "engagement_decision_service_event",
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
    end
  end
end
