module EngagementDecisionService
  module Api
    class MixpanelDispatchRunResult < Struct.new(
      :dispatch_key,
      :status,
      :detail,
      keyword_init: true
    )
    end
  end
end
