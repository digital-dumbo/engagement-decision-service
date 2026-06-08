module EngagementDecisionService
  module Domain
    class IngestionRecord < Struct.new(:ingestion_id, :status, keyword_init: true)
    end
  end
end
