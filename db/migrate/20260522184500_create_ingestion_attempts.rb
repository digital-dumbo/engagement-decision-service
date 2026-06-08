class CreateIngestionAttempts < ActiveRecord::Migration[6.1]
  def change
    create_table :ingestion_attempts do |t|
      t.references :user, null: true, foreign_key: true
      t.bigint :user_event_id
      t.string :event_id
      t.string :event_type
      t.string :session_id
      t.string :status, null: false
      t.string :failure_type
      t.string :correlation_id
      t.string :request_method
      t.string :request_path
      t.string :remote_ip
      t.string :user_agent
      t.string :error_class
      t.text :error_message
      t.jsonb :metadata, default: {}, null: false
      t.timestamps
    end

    add_foreign_key :ingestion_attempts, :user_events, column: :user_event_id
    add_index :ingestion_attempts, :user_event_id
    add_index :ingestion_attempts, :event_id
    add_index :ingestion_attempts, :correlation_id
    add_index :ingestion_attempts, :status
    add_index :ingestion_attempts, :created_at
  end
end
