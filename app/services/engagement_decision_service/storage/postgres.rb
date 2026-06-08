module EngagementDecisionService
  module Storage
    class Postgres
      attr_reader :connection,
        :interaction_event_repository,
        :mixpanel_dispatch_repository,
        :notification_candidate_repository,
        :rule_evaluation_repository

      def initialize(connection:)
        @connection = connection
        @interaction_event_repository = EngagementDecisionService::Repository::Postgres::InteractionEventsRepository.new(connection: connection)
        @mixpanel_dispatch_repository = EngagementDecisionService::Repository::Postgres::MixpanelDispatchesRepository.new(connection: connection)
        @notification_candidate_repository = EngagementDecisionService::Repository::Postgres::NotificationCandidatesRepository.new(connection: connection)
        @rule_evaluation_repository = EngagementDecisionService::Repository::Postgres::RuleEvaluationsRepository.new(connection: connection)
      end

      def ping
        connection.ping
      rescue StandardError => error
        raise EngagementDecisionService::StorageError.postgres(error)
      end
    end
  end
end
