module EngagementDecisionService
  module Repository
    class InteractionEvents
      def self.accepted_response(record)
        EngagementDecisionService::Api::IngestResponse.new(
          ingestion_id: record.ingestion_id,
          status: record.status,
          message: "event persisted; redis hot-state and rule evaluation are implemented in ruby translation"
        )
      end
    end
  end
end
