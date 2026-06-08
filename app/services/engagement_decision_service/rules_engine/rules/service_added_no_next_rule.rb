module EngagementDecisionService
  module RulesEngine
    module Rules
      class ServiceAddedNoNextRule < BaseRule
        LOOKBACK = 60

        def initialize
          super(name: "service_added_no_next", priority: 20)
        end

        def matches?(context)
          return false unless context.current_event.event_type.to_s == "service_added"

          context.event_count(
            :service_added,
            within: LOOKBACK,
            session_id: context.current_session_id
          ) >= 1 &&
            context.progress_event_count(
              within: LOOKBACK,
              session_id: context.current_session_id
            ).zero?
        end

        def decision_trace(context)
          {
            event_name: context.current_event.event_type.to_s,
            service_added_events: context.event_count(
              :service_added,
              within: LOOKBACK,
              session_id: context.current_session_id
            ),
            progressed_count: context.progress_event_count(
              within: LOOKBACK,
              session_id: context.current_session_id
            ),
            recent_window_events: context.matching_events(nil, within: LOOKBACK, session_id: context.current_session_id).length,
            cart_value: current_cart_value(context)
          }
        end

        def notification_payload(context)
          {
            title: "Your booking is almost complete",
            body: "Your selected service is saved. Choose a time slot to finish booking.",
            template_variables: {
              salon_id: context.current_event.salon_id,
              service_id: context.current_event.service_id,
              cart_value: current_cart_value(context)
            },
            priority: "high"
          }
        end

        private

        def current_cart_value(context)
          context.current_event.properties["cart_value"] || context.current_event.properties[:cart_value]
        end
      end
    end
  end
end
