module EngagementDecisionService
  module Api
    class InteractionEvent
      ATTRIBUTES = [
        :event_id,
        :event_name,
        :occurred_at,
        :user_id,
        :session_id,
        :platform,
        :screen_name,
        :salon_id,
        :service_id,
        :properties
      ].freeze

      attr_reader(*ATTRIBUTES)

      def initialize(attributes)
        @event_id = attributes.fetch(:event_id)
        @event_name = attributes.fetch(:event_name)
        @occurred_at = normalize_time(attributes.fetch(:occurred_at))
        @user_id = attributes.fetch(:user_id)
        @session_id = attributes.fetch(:session_id)
        @platform = attributes.fetch(:platform)
        @screen_name = attributes.fetch(:screen_name)
        @salon_id = attributes[:salon_id]
        @service_id = attributes[:service_id]
        @properties = attributes[:properties] || {}
      end

      def to_h
        {
          event_id: event_id,
          event_name: event_name,
          occurred_at: occurred_at,
          user_id: user_id,
          session_id: session_id,
          platform: platform,
          screen_name: screen_name,
          salon_id: salon_id,
          service_id: service_id,
          properties: properties
        }
      end

      def event_type
        event_name
      end

      def created_at
        occurred_at
      end

      def with_occurred_at(time)
        self.class.new(to_h.merge(occurred_at: time))
      end

      private

      def normalize_time(value)
        return value if value.is_a?(Time)

        Time.parse(value.to_s).utc
      end
    end
  end
end
