class AddEventIdToUserEvents < ActiveRecord::Migration[6.0]
  def up
    add_column :user_events, :event_id, :string

    execute <<~SQL
      UPDATE user_events
      SET event_id = 'evt_' || id
      WHERE event_id IS NULL
    SQL

    change_column_null :user_events, :event_id, false
    add_index :user_events, :event_id, unique: true
  end

  def down
    remove_index :user_events, :event_id
    remove_column :user_events, :event_id
  end
end
