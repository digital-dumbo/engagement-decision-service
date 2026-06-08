module EngagementDecisionService
  module Application
    class EventIngestionOrchestrator
      def initialize(store:, rule_evaluators: nil)
        @store = store
        @rule_evaluators = rule_evaluators || [
          EngagementDecisionService::Rules::RepeatSalonViewWithoutServiceAddRule.new,
          EngagementDecisionService::Rules::ServiceAddedNoNextRule.new
        ]
      end

      def ingest(event)
        state_mutation = EngagementDecisionService::Domain::RedisSessionStateMutation.from_event(event)
        record = store.persist_interaction_event(event, state_mutation)

        if record.status == EngagementDecisionService::Domain::IngestionStatus::ACCEPTED
          hot_state = store.load_session_hot_state(event.user_id, event.session_id)
          evaluations = evaluate_and_persist_rules(event, hot_state, record.ingestion_id)
          dispatch = store.build_mixpanel_dispatch(event, record.ingestion_id, hot_state, evaluations)
          store.persist_mixpanel_dispatch(dispatch)
        end

        record
      end

      private

      attr_reader :store, :rule_evaluators

      def evaluate_and_persist_rules(event, hot_state, ingestion_id)
        rule_evaluators.map do |evaluator|
          evaluation = evaluator.evaluate(event, hot_state, ingestion_id)
          persist_rule_outcome(evaluation)
          evaluation
        end
      end

      def persist_rule_outcome(evaluation)
        store.persist_rule_evaluation(evaluation)
        if evaluation.notification_candidate
          store.persist_notification_candidate(evaluation.notification_candidate)
        end
      end
    end
  end
end
