module EngagementDecisionService
  module Domain
    class RedisSessionStateMutation < Struct.new(
      :session_window_member,
      :last_ten_member,
      :counter_event_name,
      keyword_init: true
    )
      def self.from_event(event)
        serialized_event = {
          event_id: event.event_id,
          event_name: event.event_name,
          occurred_at: event.occurred_at.iso8601,
          user_id: event.user_id,
          session_id: event.session_id,
          platform: event.platform,
          screen_name: event.screen_name,
          salon_id: event.salon_id,
          service_id: event.service_id,
          properties: event.properties
        }

        new(
          session_window_member: serialized_event.dup,
          last_ten_member: serialized_event.dup,
          counter_event_name: event.event_name
        )
      end
    end
  end
end
