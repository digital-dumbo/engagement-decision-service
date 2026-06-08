module EngagementDecisionService
  module Routes
    class PublicRoutes
      def self.draw
        {
          "GET /health" => "engagement_decision_service/public#health",
          "POST /v1/events" => "engagement_decision_service/public#ingest_event"
        }
      end
    end
  end
end
