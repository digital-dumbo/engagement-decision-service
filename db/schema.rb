# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema.define(version: 2026_05_22_184500) do

  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "ingestion_attempts", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "user_event_id"
    t.string "event_id"
    t.string "event_type"
    t.string "session_id"
    t.string "status", null: false
    t.string "failure_type"
    t.string "correlation_id"
    t.string "request_method"
    t.string "request_path"
    t.string "remote_ip"
    t.string "user_agent"
    t.string "error_class"
    t.text "error_message"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["correlation_id"], name: "index_ingestion_attempts_on_correlation_id"
    t.index ["created_at"], name: "index_ingestion_attempts_on_created_at"
    t.index ["event_id"], name: "index_ingestion_attempts_on_event_id"
    t.index ["status"], name: "index_ingestion_attempts_on_status"
    t.index ["user_event_id"], name: "index_ingestion_attempts_on_user_event_id"
    t.index ["user_id"], name: "index_ingestion_attempts_on_user_id"
  end

  create_table "mixpanel_dispatches", force: :cascade do |t|
    t.string "ingestion_id", null: false
    t.string "dispatch_key", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "dispatch_status", default: "pending", null: false
    t.integer "attempt_count", default: 0, null: false
    t.text "last_error"
    t.datetime "last_attempted_at"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["dispatch_key"], name: "index_mixpanel_dispatches_on_dispatch_key", unique: true
    t.index ["dispatch_status", "created_at"], name: "idx_mixpanel_dispatches_status_created_at"
  end

  create_table "notification_candidates", force: :cascade do |t|
    t.string "ingestion_id", null: false
    t.bigint "user_id", null: false
    t.string "session_id", null: false
    t.string "rule_id", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.jsonb "template_variables", default: {}
    t.string "priority", default: "normal", null: false
    t.string "delivery_status", default: "pending", null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["user_id", "session_id", "created_at"], name: "idx_notification_candidates_user_session_created_at"
  end

  create_table "notification_logs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "rule_name", null: false
    t.jsonb "payload", default: {}
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["created_at"], name: "index_notification_logs_on_created_at"
    t.index ["user_id", "rule_name"], name: "index_notification_logs_on_user_id_and_rule_name"
    t.index ["user_id"], name: "index_notification_logs_on_user_id"
  end

  create_table "rule_evaluations", force: :cascade do |t|
    t.string "ingestion_id", null: false
    t.bigint "user_id", null: false
    t.string "session_id", null: false
    t.string "rule_id", null: false
    t.boolean "matched", null: false
    t.jsonb "decision_trace", default: {}
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["user_id", "session_id", "created_at"], name: "index_rule_evaluations_on_user_id_and_session_id_and_created_at"
  end

  create_table "user_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "event_type", null: false
    t.string "session_id"
    t.string "salon_id"
    t.string "service_id"
    t.jsonb "properties", default: {}
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "event_id", null: false
    t.index ["created_at"], name: "index_user_events_on_created_at"
    t.index ["event_id"], name: "index_user_events_on_event_id", unique: true
    t.index ["user_id", "event_type"], name: "index_user_events_on_user_id_and_event_type"
    t.index ["user_id", "session_id", "created_at"], name: "index_user_events_on_user_id_and_session_id_and_created_at"
    t.index ["user_id"], name: "index_user_events_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.string "push_token"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "ingestion_attempts", "user_events"
  add_foreign_key "ingestion_attempts", "users"
  add_foreign_key "notification_logs", "users"
  add_foreign_key "user_events", "users"
end
