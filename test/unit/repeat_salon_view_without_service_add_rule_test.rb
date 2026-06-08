require_relative "../test_helper"

class RepeatSalonViewWithoutServiceAddRuleTest < Minitest::Test
  def test_matches_after_repeated_salon_views_without_service_add
    rule = EngagementDecisionService::Rules::RepeatSalonViewWithoutServiceAddRule.new
    event = sample_event(event_name: "salon_detail_viewed", salon_id: "salon-1")
    hot_state = EngagementDecisionService::Api::SessionHotState.new(
      user_id: event.user_id,
      session_id: event.session_id,
      recent_window_events: [
        sample_event(event_id: "evt_0", event_name: "salon_detail_viewed", salon_id: "salon-1"),
        event
      ]
    )

    evaluation = rule.evaluate(event, hot_state, "ing-1")

    assert_equal true, evaluation.matched
    refute_nil evaluation.notification_candidate
    assert_equal "repeat_salon_view_without_service_add", evaluation.rule_id
  end

  def test_does_not_match_when_service_added_exists
    rule = EngagementDecisionService::Rules::RepeatSalonViewWithoutServiceAddRule.new
    event = sample_event(event_name: "salon_detail_viewed", salon_id: "salon-1")
    hot_state = EngagementDecisionService::Api::SessionHotState.new(
      user_id: event.user_id,
      session_id: event.session_id,
      recent_window_events: [
        sample_event(event_id: "evt_0", event_name: "salon_detail_viewed", salon_id: "salon-1"),
        sample_event(event_id: "evt_9", event_name: "service_added", salon_id: "salon-1")
      ]
    )

    evaluation = rule.evaluate(event, hot_state, "ing-1")

    assert_equal false, evaluation.matched
    assert_nil evaluation.notification_candidate
  end
end
