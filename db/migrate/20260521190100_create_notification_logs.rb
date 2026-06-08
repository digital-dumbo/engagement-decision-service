class CreateNotificationLogs < ActiveRecord::Migration[6.0]
  def change
    create_table :notification_logs do |t|
      t.references :user, null: false, foreign_key: true
      t.string :rule_name, null: false
      t.jsonb :payload, default: {}
      t.timestamps
    end

    add_index :notification_logs, [:user_id, :rule_name]
    add_index :notification_logs, :created_at
  end
end
