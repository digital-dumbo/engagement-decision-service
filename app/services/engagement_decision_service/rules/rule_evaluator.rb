module EngagementDecisionService
  module Rules
    class RuleEvaluator
      def evaluate(_event, _hot_state, _ingestion_id)
        raise NotImplementedError, "rule evaluators must implement #evaluate"
      end
    end
  end
end
