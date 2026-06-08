module EngagementDecisionService
  module RulesEngine
    module Rules
      class RepeatSalonViewWithoutServiceAddRule < BaseRule
        LOOKBACK = 60

        def initialize
          super(name: "repeat_salon_view_without_service_add", priority: 10)
        end

        def matches?(context)
          return false unless context.current_event.event_type.to_s == "salon_detail_viewed"
          return false unless context.current_event.salon_id

          context.event_count(
            :salon_detail_viewed,
            within: LOOKBACK,
            session_id: context.current_session_id,
            filters: { salon_id: context.current_event.salon_id }
          ) >= 2 &&
            context.event_count(
              :service_added,
              within: LOOKBACK,
              session_id: context.current_session_id,
              filters: { salon_id: context.current_event.salon_id }
            ).zero?
        end

        def decision_trace(context)
          {
            event_name: context.current_event.event_type.to_s,
            salon_id: context.current_event.salon_id,
            salon_view_count: context.event_count(
              :salon_detail_viewed,
              within: LOOKBACK,
              session_id: context.current_session_id,
              filters: { salon_id: context.current_event.salon_id }
            ),
            service_added_count: context.event_count(
              :service_added,
              within: LOOKBACK,
              session_id: context.current_session_id,
              filters: { salon_id: context.current_event.salon_id }
            ),
            recent_window_events: context.matching_events(nil, within: LOOKBACK, session_id: context.current_session_id).length
          }
        end

        def notification_payload(context)
          {
            title: "Need help choosing a service?",
            body: "Popular first-time picks are ready for this salon. Complete your booking in a few taps.",
            template_variables: {
              salon_id: context.current_event.salon_id,
              salon_view_count: context.event_count(
                :salon_detail_viewed,
                within: LOOKBACK,
                session_id: context.current_session_id,
                filters: { salon_id: context.current_event.salon_id }
              )
            },
            priority: "normal"
          }
        end
      end
    end
  end
end
