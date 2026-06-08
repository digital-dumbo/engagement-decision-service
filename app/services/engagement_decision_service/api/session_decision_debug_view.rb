module EngagementDecisionService
  module Api
    class SessionDecisionDebugView < Struct.new(
      :session_id,
      :rule_evaluations,
      :notification_candidates,
      keyword_init: true
    )
      def initialize(attributes = {})
        attributes = attributes.dup
        attributes[:rule_evaluations] ||= []
        attributes[:notification_candidates] ||= []
        super(attributes)
      end
    end
  end
end
