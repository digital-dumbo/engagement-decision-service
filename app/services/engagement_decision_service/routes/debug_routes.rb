module EngagementDecisionService
  module Routes
    class DebugRoutes
      def self.draw
        {
          "GET /v1/debug/session-hot-state/:user_id/:session_id" => "engagement_decision_service/debug#session_hot_state",
          "GET /v1/debug/session-decisions/:session_id" => "engagement_decision_service/debug#session_decisions",
          "POST /v1/debug/mixpanel-dispatch/process/:limit" => "engagement_decision_service/debug#process_mixpanel_dispatches"
        }
      end
    end
  end
end
