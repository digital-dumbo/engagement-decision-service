module EngagementDecisionService
  module Domain
    class MixpanelDispatchRecord < Struct.new(
      :ingestion_id,
      :dispatch_key,
      :payload,
      keyword_init: true
    )
    end
  end
end
