require_relative "../test_helper"

class ServiceAddedNoNextRuleTest < Minitest::Test
  def test_matches_when_service_added_and_no_progress_event_exists
    rule = EngagementDecisionService::Rules::ServiceAddedNoNextRule.new
    event = sample_event(event_name: "service_added", service_id: "svc-1", properties: { "cart_value" => 299 })
    hot_state = EngagementDecisionService::Api::SessionHotState.new(
      user_id: event.user_id,
      session_id: event.session_id,
      recent_window_events: [event]
    )

    evaluation = rule.evaluate(event, hot_state, "ing-2")

    assert_equal true, evaluation.matched
    assert_equal "high", evaluation.notification_candidate.priority
  end

  def test_does_not_match_when_progress_event_exists
    rule = EngagementDecisionService::Rules::ServiceAddedNoNextRule.new
    event = sample_event(event_name: "service_added", service_id: "svc-1")
    hot_state = EngagementDecisionService::Api::SessionHotState.new(
      user_id: event.user_id,
      session_id: event.session_id,
      recent_window_events: [
        event,
        sample_event(event_id: "evt-2", event_name: "proceed_to_next_clicked")
      ]
    )

    evaluation = rule.evaluate(event, hot_state, "ing-2")

    assert_equal false, evaluation.matched
    assert_nil evaluation.notification_candidate
  end
end
