module EngagementDecisionService
  module Runtime
    class SessionHotStateLoader
      def initialize(session_state_repository:)
        @session_state_repository = session_state_repository
      end

      def load(user_id:, session_id:)
        hot_state = session_state_repository.load_session_hot_state(user_id, session_id)
        return hot_state unless hot_state.last_ten_events.empty? || hot_state.recent_window_events.empty?

        rebuild_from_database(user_id: user_id, session_id: session_id)
      end

      private

      attr_reader :session_state_repository

      def rebuild_from_database(user_id:, session_id:)
        scope = EngagementDecisionService::UserEvent.where(user_id: user_id, session_id: session_id)
        last_ten_events = scope.order(created_at: :desc).limit(10).to_a
        recent_window_events = scope.where("created_at >= ?", 60.seconds.ago).order(created_at: :asc).to_a

        EngagementDecisionService::Api::SessionHotState.new(
          user_id: user_id.to_s,
          session_id: session_id.to_s,
          last_ten_events: last_ten_events,
          recent_window_events: recent_window_events
        )
      end
    end
  end
end
