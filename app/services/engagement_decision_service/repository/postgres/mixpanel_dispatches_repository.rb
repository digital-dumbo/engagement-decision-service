module EngagementDecisionService
  module Repository
    module Postgres
      class MixpanelDispatchesRepository
        def initialize(connection:)
          @connection = connection
        end

        def persist(dispatch)
          connection.insert_mixpanel_dispatch(dispatch)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        def load_pending(limit)
          connection.pending_mixpanel_dispatches(limit).map do |row|
            EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
              ingestion_id: row.fetch(:ingestion_id),
              dispatch_key: row.fetch(:dispatch_key),
              payload: row.fetch(:payload)
            )
          end
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        def mark_sent(dispatch_key)
          connection.mark_mixpanel_dispatch_sent(dispatch_key)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        def mark_failed(dispatch_key, error_message)
          connection.mark_mixpanel_dispatch_failed(dispatch_key, error_message)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        private

        attr_reader :connection
      end
    end
  end
end
