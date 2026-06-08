module EngagementDecisionService
  module Rules
    class ServiceAddedNoNextRule < RuleEvaluator
      RULE_ID = "service_added_no_next".freeze
      PROGRESS_EVENTS = %w[
        proceed_to_next_clicked
        slot_selected
        booking_confirmed
        appointment_confirmed
      ].freeze

      def evaluate(event, hot_state, ingestion_id)
        service_added_events = hot_state.recent_window_events.count do |candidate|
          candidate.event_name == "service_added"
        end
        progressed_count = hot_state.recent_window_events.count do |candidate|
          PROGRESS_EVENTS.include?(candidate.event_name)
        end
        cart_value = event.properties.fetch("cart_value", event.properties.fetch(:cart_value, nil))
        matched = event.event_name == "service_added" &&
          service_added_events >= 1 &&
          progressed_count.zero?

        notification_candidate = if matched
          EngagementDecisionService::Domain::NotificationCandidateRecord.new(
            ingestion_id: ingestion_id,
            user_id: event.user_id,
            session_id: event.session_id,
            rule_id: RULE_ID,
            title: "Your booking is almost complete",
            body: "Your selected service is saved. Choose a time slot to finish booking.",
            template_variables: {
              salon_id: event.salon_id,
              service_id: event.service_id,
              service_added_events: service_added_events,
              progressed_count: progressed_count,
              cart_value: cart_value
            },
            priority: "high"
          )
        end

        EngagementDecisionService::Domain::RuleEvaluationRecord.new(
          ingestion_id: ingestion_id,
          user_id: event.user_id,
          session_id: event.session_id,
          rule_id: RULE_ID,
          matched: matched,
          decision_trace: {
            event_name: event.event_name,
            service_added_events: service_added_events,
            progressed_count: progressed_count,
            recent_window_events: hot_state.recent_window_events.length,
            cart_value: cart_value
          },
          notification_candidate: notification_candidate
        )
      end
    end
  end
end
