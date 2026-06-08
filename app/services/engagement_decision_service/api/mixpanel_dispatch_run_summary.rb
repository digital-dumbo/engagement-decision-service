module EngagementDecisionService
  module Api
    class MixpanelDispatchRunSummary < Struct.new(
      :dry_run,
      :processed,
      keyword_init: true
    )
      def initialize(attributes = {})
        attributes = attributes.dup
        attributes[:processed] ||= []
        super(attributes)
      end
    end
  end
end
