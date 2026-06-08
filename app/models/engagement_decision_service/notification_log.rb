module EngagementDecisionService
  class NotificationLog < (defined?(ApplicationRecord) ? ApplicationRecord : Object)
    if defined?(ApplicationRecord)
      self.table_name = "notification_logs"

      belongs_to :user, class_name: "User", inverse_of: :engagement_decision_notification_logs

      def self.already_sent?(user, rule_name, within:)
        where(user: user, rule_name: rule_name)
          .where("created_at >= ?", Time.current - within)
          .exists?
      end
    end
  end
end
