module EngagementDecisionService
  class PublicController
    def initialize(app_state:)
      @app_state = app_state
    end

    def health
      app_state.fetch(:storage).ping
      EngagementDecisionService::Api::HealthResponse.new(
        status: "ok",
        service: "engagement-decision-service"
      )
    end

    def ingest_event(payload)
      event = payload.is_a?(EngagementDecisionService::Api::InteractionEvent) ? payload : EngagementDecisionService::Api::InteractionEvent.new(payload)
      app_state.fetch(:ingestion_service).ingest(event)
    end

    private

    attr_reader :app_state
  end
end
