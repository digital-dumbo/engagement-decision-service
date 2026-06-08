module EngagementDecisionService
  class PushNotificationJob < BaseJob
    queue_as :notifications if respond_to?(:queue_as)

    def perform(user_id:, rule_name:, payload:, correlation_id: nil, push_service: default_push_service)
      EngagementDecisionService::Runtime::StructuredLogger.info(
        "push_notification_job_started",
        EngagementDecisionService::Runtime::StructuredLogger.context(
          user_id: user_id,
          rule_id: rule_name,
          correlation_id: correlation_id,
          job_class: self.class.name
        )
      )
      return { user_id: user_id, rule_name: rule_name, payload: payload } unless push_service

      push_service.send(
        user_id: user_id,
        rule_name: rule_name,
        payload: payload
      )
    end

    private

    def default_push_service
      nil
    end
  end
end
