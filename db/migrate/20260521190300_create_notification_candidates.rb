class CreateNotificationCandidates < ActiveRecord::Migration[6.0]
  def change
    create_table :notification_candidates do |t|
      t.string :ingestion_id, null: false
      t.bigint :user_id, null: false
      t.string :session_id, null: false
      t.string :rule_id, null: false
      t.string :title, null: false
      t.text :body, null: false
      t.jsonb :template_variables, default: {}
      t.string :priority, null: false, default: "normal"
      t.string :delivery_status, null: false, default: "pending"
      t.timestamps
    end

    add_index :notification_candidates, [:user_id, :session_id, :created_at], name: "idx_notification_candidates_user_session_created_at"
  end
end
