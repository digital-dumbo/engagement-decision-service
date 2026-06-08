module EngagementDecisionService
  class DebugController
    def initialize(app_state:)
      @app_state = app_state
    end

    def session_hot_state(user_id:, session_id:)
      app_state.fetch(:storage).load_session_hot_state(user_id, session_id)
    end

    def session_decisions(session_id:)
      app_state.fetch(:storage).load_session_decision_debug_view(session_id)
    end

    def process_mixpanel_dispatches(limit:)
      app_state.fetch(:mixpanel_dispatch_service).process_pending(limit)
    end

    private

    attr_reader :app_state
  end
end
