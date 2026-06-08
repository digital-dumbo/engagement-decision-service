require_relative "../test_helper"

class RulesEngineContextTest < Minitest::Test
  FakeRuleEvent = Struct.new(
    :event_type,
    :created_at,
    :session_id,
    :salon_id,
    :service_id,
    :properties,
    keyword_init: true
  )

  def test_counts_events_within_window_and_session
    now = Time.now.utc
    history = [
      FakeRuleEvent.new(event_type: "salon_detail_viewed", created_at: now - 30, session_id: "session-1", salon_id: "salon-1", properties: {}),
      FakeRuleEvent.new(event_type: "salon_detail_viewed", created_at: now - 20, session_id: "session-1", salon_id: "salon-1", properties: {}),
      FakeRuleEvent.new(event_type: "service_added", created_at: now - 10, session_id: "session-2", salon_id: "salon-1", properties: {})
    ]
    current_event = sample_event(event_name: "salon_detail_viewed", session_id: "session-1", salon_id: "salon-1")

    context = EngagementDecisionService::RulesEngine::Context.new(
      user: Object.new,
      current_event: current_event,
      event_history: history
    )

    assert_equal 2, context.event_count(:salon_detail_viewed, within: 60, session_id: "session-1")
    assert_equal 0, context.event_count(:service_added, within: 60, session_id: "session-1")
  end

  def test_detects_sequence
    now = Time.now.utc
    history = [
      FakeRuleEvent.new(event_type: "view", created_at: now - 30, session_id: "session-1", properties: {}),
      FakeRuleEvent.new(event_type: "add", created_at: now - 20, session_id: "session-1", properties: {}),
      FakeRuleEvent.new(event_type: "checkout", created_at: now - 10, session_id: "session-1", properties: {})
    ]
    context = EngagementDecisionService::RulesEngine::Context.new(
      user: Object.new,
      current_event: sample_event,
      event_history: history
    )

    assert_equal true, context.sequence_occurred?(:view, :add, :checkout)
  end
end
