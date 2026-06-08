require_relative "../test_helper"

class StorageFacadeTest < Minitest::Test
  def test_persist_interaction_event_updates_redis_for_accepted_event
    storage, connection, redis = build_storage_facade
    event = sample_event(event_id: "evt-accepted", event_name: "service_added", properties: { "cart_value" => 299 })
    mutation = EngagementDecisionService::Domain::RedisSessionStateMutation.from_event(event)

    record = storage.persist_interaction_event(event, mutation)

    assert_equal "accepted", record.status
    assert_equal 1, connection.interaction_events.length
    assert_equal 1, redis.lists.values.flatten.length
    assert redis.strings.keys.any? { |key| key.include?("service_added_no_next") }
  end

  def test_duplicate_event_does_not_duplicate_redis_state
    storage, _connection, redis = build_storage_facade
    event = sample_event(event_id: "evt-dup")
    mutation = EngagementDecisionService::Domain::RedisSessionStateMutation.from_event(event)

    storage.persist_interaction_event(event, mutation)
    storage.persist_interaction_event(event, mutation)

    assert_equal 1, redis.lists.values.flatten.length
  end

  def test_load_session_hot_state_falls_back_to_postgres_when_redis_is_empty
    storage, connection, _redis = build_storage_facade
    event = sample_event(event_id: "evt-pg", event_name: "salon_detail_viewed")
    connection.insert_interaction_event("ing-pg", event)

    hot_state = storage.load_session_hot_state(event.user_id, event.session_id)

    assert_equal 1, hot_state.last_ten_events.length
    assert_equal "evt-pg", hot_state.last_ten_events.first.event_id
  end

  def test_builds_mixpanel_dispatch_payload
    storage, _connection, _redis = build_storage_facade
    event = sample_event
    hot_state = EngagementDecisionService::Api::SessionHotState.new(
      user_id: event.user_id,
      session_id: event.session_id,
      last_ten_events: [event],
      recent_window_events: [event]
    )
    evaluation = EngagementDecisionService::Domain::RuleEvaluationRecord.new(
      ingestion_id: "ing-1",
      user_id: event.user_id,
      session_id: event.session_id,
      rule_id: "rule-1",
      matched: true,
      decision_trace: {},
      notification_candidate: nil
    )

    dispatch = storage.build_mixpanel_dispatch(event, "ing-1", hot_state, [evaluation])

    assert_equal "mixpanel:ing-1", dispatch.dispatch_key
    assert_equal ["rule-1"], dispatch.payload[:properties][:matched_rules]
  end
end
