require_relative "../test_helper"

class RedisKeySpaceTest < Minitest::Test
  def test_builds_expected_keys
    keys = EngagementDecisionService::RedisKeySpace.new("analytics")

    assert_equal "analytics/session_window/user-1/session-1", keys.session_window("user-1", "session-1")
    assert_equal "analytics/session_last10/user-1/session-1", keys.session_last_ten("user-1", "session-1")
    assert_equal "analytics/session_counters/user-1/session-1", keys.session_counters("user-1", "session-1")
    assert_equal "analytics/idle_timer/user-1/session-1/service_added_no_next", keys.idle_timer("user-1", "session-1", "service_added_no_next")
  end
end
