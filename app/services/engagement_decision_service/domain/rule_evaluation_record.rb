module EngagementDecisionService
  module Domain
    class RuleEvaluationRecord < Struct.new(
      :ingestion_id,
      :user_id,
      :session_id,
      :rule_id,
      :matched,
      :decision_trace,
      :notification_candidate,
      keyword_init: true
    )
    end
  end
end
