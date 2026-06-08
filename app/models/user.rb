class User < ApplicationRecord
  self.table_name = "users"

  has_many :user_events,
    class_name: "EngagementDecisionService::UserEvent",
    foreign_key: :user_id,
    inverse_of: :user

  has_many :engagement_decision_user_events,
    class_name: "EngagementDecisionService::UserEvent",
    foreign_key: :user_id,
    inverse_of: :user

  has_many :engagement_decision_notification_logs,
    class_name: "EngagementDecisionService::NotificationLog",
    foreign_key: :user_id,
    inverse_of: :user
end
