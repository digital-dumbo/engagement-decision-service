module EngagementDecisionService
  module Api
    class SessionHotState < Struct.new(
      :user_id,
      :session_id,
      :last_ten_events,
      :recent_window_events,
      keyword_init: true
    )
      def initialize(attributes = {})
        attributes = attributes.dup
        attributes[:last_ten_events] ||= []
        attributes[:recent_window_events] ||= []
        super(attributes)
      end
    end
  end
end
