module EngagementDecisionService
  class EvaluateRulesJob < BaseJob
    queue_as :rules_engine if respond_to?(:queue_as)

    def perform(user:, event:, event_history: nil, correlation_id: nil, processor_class: default_processor_class, **dependencies)
      EngagementDecisionService::Runtime::StructuredLogger.info(
        "evaluate_rules_job_started",
        EngagementDecisionService::Runtime::StructuredLogger.context(
          user: user,
          event: event,
          correlation_id: correlation_id,
          job_class: self.class.name
        )
      )
      processor_class.new(
        user: user,
        event: event,
        event_history: event_history,
        correlation_id: correlation_id,
        **dependencies
      ).call
    end

    private

    def default_processor_class
      EngagementDecisionService::RulesEngine::Processor
    end
  end
end
