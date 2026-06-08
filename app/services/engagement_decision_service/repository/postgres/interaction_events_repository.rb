module EngagementDecisionService
  module Repository
    module Postgres
      class InteractionEventsRepository
        def initialize(connection:)
          @connection = connection
        end

        def persist_raw_event(event)
          ingestion_id = "ing_#{(Time.now.to_f * 1_000_000).to_i}_#{event.event_id}"
          inserted = connection.insert_interaction_event(ingestion_id, event)

          if inserted
            return EngagementDecisionService::Domain::IngestionRecord.new(
              ingestion_id: ingestion_id,
              status: EngagementDecisionService::Domain::IngestionStatus::ACCEPTED
            )
          end

          existing_ingestion_id = connection.find_ingestion_id_by_event_id(event.event_id)
          EngagementDecisionService::Domain::IngestionRecord.new(
            ingestion_id: existing_ingestion_id,
            status: EngagementDecisionService::Domain::IngestionStatus::DUPLICATE
          )
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        def load_session_hot_state(user_id, session_id)
          last_ten_rows = connection.last_ten_interaction_events(user_id, session_id)
          recent_window_rows = connection.recent_interaction_events(user_id, session_id, 60)

          EngagementDecisionService::Api::SessionHotState.new(
            user_id: user_id,
            session_id: session_id,
            last_ten_events: last_ten_rows.map { |row| build_event(row) },
            recent_window_events: recent_window_rows.map { |row| build_event(row) }
          )
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.postgres(error)
        end

        private

        attr_reader :connection

        def build_event(row)
          EngagementDecisionService::Api::InteractionEvent.new(
            event_id: row.fetch(:event_id),
            event_name: row.fetch(:event_name),
            occurred_at: row.fetch(:occurred_at),
            user_id: row.fetch(:user_id),
            session_id: row.fetch(:session_id),
            platform: row.fetch(:platform),
            screen_name: row.fetch(:screen_name),
            salon_id: row[:salon_id],
            service_id: row[:service_id],
            properties: row[:properties] || {}
          )
        end
      end
    end
  end
end
