module EngagementDecisionService
  module Services
    class EventIngestionService
      def initialize(orchestrator:)
        @orchestrator = orchestrator
      end

      def ingest(event)
        record = orchestrator.ingest(event)
        EngagementDecisionService::Repository::InteractionEvents.accepted_response(record)
      end

      private

      attr_reader :orchestrator
    end
  end
end
