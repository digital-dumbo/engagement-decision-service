module EngagementDecisionService
  class IngestionAttempt < (defined?(ApplicationRecord) ? ApplicationRecord : Object)
    if defined?(ApplicationRecord)
      self.table_name = "ingestion_attempts"

      belongs_to :user, class_name: "User", optional: true
      belongs_to :user_event, class_name: "EngagementDecisionService::UserEvent", optional: true

      validates :status, presence: true, inclusion: { in: %w[accepted duplicate failed] }

      scope :recent, -> { order(created_at: :desc) }
      scope :for_event_id, ->(event_id) { where(event_id: event_id) }
      scope :for_correlation_id, ->(correlation_id) { where(correlation_id: correlation_id) }
      scope :for_session_id, ->(session_id) { where(session_id: session_id) }
      scope :with_status, ->(status) { where(status: status) }
    end
  end
end
