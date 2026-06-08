module EngagementDecisionService
  module Repository
    module Postgres
      class NotificationCandidatesRepository
        def initialize(connection:)
          @connection = connection
        end

        def persist(candidate)
          connection.insert_notification_candidate(candidate)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        def load_by_session(session_id)
          connection.notification_candidates_for_session(session_id).map do |row|
            EngagementDecisionService::Domain::NotificationCandidateRecord.new(
              ingestion_id: row.fetch(:ingestion_id),
              user_id: row.fetch(:user_id),
              session_id: row.fetch(:session_id),
              rule_id: row.fetch(:rule_id),
              title: row.fetch(:title),
              body: row.fetch(:body),
              template_variables: row.fetch(:template_variables),
              priority: row.fetch(:priority)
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
