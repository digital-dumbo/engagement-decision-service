module EngagementDecisionService
  module Domain
    class NotificationCandidateRecord < Struct.new(
      :ingestion_id,
      :user_id,
      :session_id,
      :rule_id,
      :title,
      :body,
      :template_variables,
      :priority,
      keyword_init: true
    )
    end
  end
end
