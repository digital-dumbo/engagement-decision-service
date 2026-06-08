class CreateUserEvents < ActiveRecord::Migration[6.0]
  def change
    create_table :user_events do |t|
      t.references :user, null: false, foreign_key: true
      t.string :event_type, null: false
      t.string :session_id
      t.string :salon_id
      t.string :service_id
      t.jsonb :properties, default: {}
      t.timestamps
    end

    add_index :user_events, [:user_id, :event_type]
    add_index :user_events, :created_at
    add_index :user_events, [:user_id, :session_id, :created_at]
  end
end
