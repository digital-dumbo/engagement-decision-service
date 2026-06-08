class CreateMixpanelDispatches < ActiveRecord::Migration[6.0]
  def change
    create_table :mixpanel_dispatches do |t|
      t.string :ingestion_id, null: false
      t.string :dispatch_key, null: false
      t.jsonb :payload, null: false, default: {}
      t.string :dispatch_status, null: false, default: "pending"
      t.integer :attempt_count, null: false, default: 0
      t.text :last_error
      t.datetime :last_attempted_at
      t.timestamps
    end

    add_index :mixpanel_dispatches, :dispatch_key, unique: true
    add_index :mixpanel_dispatches, [:dispatch_status, :created_at], name: "idx_mixpanel_dispatches_status_created_at"
  end
end
