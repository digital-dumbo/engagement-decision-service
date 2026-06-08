class CreateRuleEvaluations < ActiveRecord::Migration[6.0]
  def change
    create_table :rule_evaluations do |t|
      t.string :ingestion_id, null: false
      t.bigint :user_id, null: false
      t.string :session_id, null: false
      t.string :rule_id, null: false
      t.boolean :matched, null: false
      t.jsonb :decision_trace, default: {}
      t.timestamps
    end

    add_index :rule_evaluations, [:user_id, :session_id, :created_at]
  end
end
