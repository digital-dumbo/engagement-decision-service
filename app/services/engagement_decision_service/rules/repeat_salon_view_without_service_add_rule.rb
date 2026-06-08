module EngagementDecisionService
  module Rules
    class RepeatSalonViewWithoutServiceAddRule < RuleEvaluator
      RULE_ID = "repeat_salon_view_without_service_add".freeze

      def evaluate(event, hot_state, ingestion_id)
        unless event.salon_id
          return build_evaluation(
            event: event,
            ingestion_id: ingestion_id,
            matched: false,
            decision_trace: {
              reason: "missing_salon_id",
              event_name: event.event_name
            }
          )
        end

        target_salon_id = event.salon_id
        salon_view_count = hot_state.recent_window_events.count do |candidate|
          candidate.event_name == "salon_detail_viewed" && candidate.salon_id == target_salon_id
        end
        service_added_count = hot_state.recent_window_events.count do |candidate|
          candidate.event_name == "service_added" && candidate.salon_id == target_salon_id
        end
        matched = event.event_name == "salon_detail_viewed" &&
          salon_view_count >= 2 &&
          service_added_count.zero?

        notification_candidate = if matched
          EngagementDecisionService::Domain::NotificationCandidateRecord.new(
            ingestion_id: ingestion_id,
            user_id: event.user_id,
            session_id: event.session_id,
            rule_id: RULE_ID,
            title: "Need help choosing a service?",
            body: "Popular first-time picks are ready for this salon. Complete your booking in a few taps.",
            template_variables: {
              salon_id: target_salon_id,
              salon_view_count: salon_view_count,
              service_added_count: service_added_count
            },
            priority: "normal"
          )
        end

        build_evaluation(
          event: event,
          ingestion_id: ingestion_id,
          matched: matched,
          decision_trace: {
            event_name: event.event_name,
            target_salon_id: target_salon_id,
            salon_view_count: salon_view_count,
            service_added_count: service_added_count,
            recent_window_events: hot_state.recent_window_events.length
          },
          notification_candidate: notification_candidate
        )
      end

      private

      def build_evaluation(event:, ingestion_id:, matched:, decision_trace:, notification_candidate: nil)
        EngagementDecisionService::Domain::RuleEvaluationRecord.new(
          ingestion_id: ingestion_id,
          user_id: event.user_id,
          session_id: event.session_id,
          rule_id: RULE_ID,
          matched: matched,
          decision_trace: decision_trace,
          notification_candidate: notification_candidate
        )
      end
    end
  end
end
