module EngagementDecisionService
  module Repository
    module Postgres
      class RuleEvaluationsRepository
        def initialize(connection:)
          @connection = connection
        end

        def persist(evaluation)
          connection.insert_rule_evaluation(evaluation)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        def load_by_session(session_id)
          connection.rule_evaluations_for_session(session_id).map do |row|
            EngagementDecisionService::Domain::RuleEvaluationRecord.new(
              ingestion_id: row.fetch(:ingestion_id),
              user_id: row.fetch(:user_id),
              session_id: row.fetch(:session_id),
              rule_id: row.fetch(:rule_id),
              matched: row.fetch(:matched),
              decision_trace: row.fetch(:decision_trace),
              notification_candidate: nil
            )
          end
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        private

        attr_reader :connection
      end
    end
  end
end
