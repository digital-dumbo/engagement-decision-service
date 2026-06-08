module EngagementDecisionService
  class NotificationCandidate < (defined?(ApplicationRecord) ? ApplicationRecord : Object)
    if defined?(ApplicationRecord)
      self.table_name = "notification_candidates"

      scope :for_session, ->(session_id) { where(session_id: session_id).order(created_at: :desc) }
    end
  end
end
