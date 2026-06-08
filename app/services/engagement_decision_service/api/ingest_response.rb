module EngagementDecisionService
  module Api
    class IngestResponse < Struct.new(:ingestion_id, :status, :message, keyword_init: true)
      def to_h
        {
          ingestion_id: ingestion_id,
          status: status,
          message: message
        }
      end
    end
  end
end
