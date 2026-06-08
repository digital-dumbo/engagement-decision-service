module EngagementDecisionService
  class UserEvent < (defined?(ApplicationRecord) ? ApplicationRecord : Object)
    if defined?(ApplicationRecord)
      self.table_name = "user_events"

      belongs_to :user, class_name: "User", inverse_of: :engagement_decision_user_events
      has_many :ingestion_attempts, class_name: "EngagementDecisionService::IngestionAttempt", foreign_key: :user_event_id, dependent: :nullify
      attr_accessor :duplicate_ingest, :ingestion_attempt_id, :ingestion_status
      validates :event_id, presence: true, uniqueness: true

      scope :recent, ->(duration_seconds) { where("created_at >= ?", Time.current - duration_seconds) }
      scope :of_type, ->(type) { where(event_type: type.to_s) }
      scope :ordered, -> { order(created_at: :asc) }

      def event_name
        event_type
      end

      def duplicate_ingest?
        !!duplicate_ingest
      end

      def occurred_at
        created_at
      end

      def platform
        properties["platform"] || properties[:platform]
      end

      def screen_name
        properties["screen_name"] || properties[:screen_name]
      end
    end
  end
end
