require_relative "../rails_test_helper"

class DebugRequestTest < ActionDispatch::IntegrationTest
  def test_session_decisions_returns_repeat_view_candidate
    user = create_user

    perform_enqueued_jobs do
      post "/api/v1/events",
        params: {
          user_id: user.id,
          event_type: "salon_detail_viewed",
          properties: {
            event_id: "evt-debug-a1",
            session_id: "session-debug-repeat",
            salon_id: "salon-debug-1",
            platform: "ios",
            screen_name: "salon_detail"
          }
        },
        as: :json

      post "/api/v1/events",
        params: {
          user_id: user.id,
          event_type: "salon_detail_viewed",
          properties: {
            event_id: "evt-debug-a2",
            session_id: "session-debug-repeat",
            salon_id: "salon-debug-1",
            platform: "ios",
            screen_name: "salon_detail"
          }
        },
        as: :json
    end

    get "/api/v1/debug/session-decisions/session-debug-repeat", headers: debug_auth_headers

    assert_response :success
    assert_equal "session-debug-repeat", json_response["session_id"]
    assert_equal "repeat_salon_view_without_service_add", json_response["notification_candidates"].first["rule_id"]
  end

  def test_session_decisions_returns_service_added_candidate
    user = create_user

    perform_enqueued_jobs do
      post "/api/v1/events",
        params: {
          user_id: user.id,
          event_type: "service_added",
          properties: {
            event_id: "evt-debug-b1",
            session_id: "session-debug-service",
            salon_id: "salon-debug-2",
            service_id: "service-debug-1",
            platform: "ios",
            screen_name: "salon_detail",
            cart_value: 299
          }
        },
        as: :json
    end

    get "/api/v1/debug/session-decisions/session-debug-service", headers: debug_auth_headers

    assert_response :success
    assert_equal "service_added_no_next", json_response["notification_candidates"].first["rule_id"]
    assert_equal "high", json_response["notification_candidates"].first["priority"]
  end

  def test_session_hot_state_returns_recent_events
    user = create_user

    post "/api/v1/events",
      params: {
        user_id: user.id,
        event_type: "salon_detail_viewed",
        properties: {
          event_id: "evt-debug-c1",
          session_id: "session-debug-hot-state",
          salon_id: "salon-debug-3",
          platform: "ios",
          screen_name: "salon_detail"
        }
      },
      as: :json

    get "/api/v1/debug/session-hot-state/#{user.id}/session-debug-hot-state", headers: debug_auth_headers

    assert_response :success
    assert_equal "session-debug-hot-state", json_response["session_id"]
    assert_operator json_response["last_ten_events"].length, :>=, 1
    assert_operator json_response["recent_window_events"].length, :>=, 1
  end

  def test_ingestion_attempts_returns_duplicate_history_for_event_id
    user = create_user

    2.times do
      post "/api/v1/events",
        params: {
          user_id: user.id,
          event_type: "salon_detail_viewed",
          properties: {
            event_id: "evt-debug-dup-1",
            session_id: "session-debug-dup",
            salon_id: "salon-debug-dup",
            platform: "ios",
            screen_name: "salon_detail"
          }
        },
        as: :json
    end

    get "/api/v1/debug/ingestion-attempts", params: { event_id: "evt-debug-dup-1" }, headers: debug_auth_headers

    assert_response :success
    assert_equal "evt-debug-dup-1", json_response["filters"]["event_id"]
    assert_equal 2, json_response["ingestion_attempts"].length
    assert_equal %w[duplicate accepted], json_response["ingestion_attempts"].map { |attempt| attempt["status"] }
  end

  def test_ingestion_attempts_filters_failed_attempts
    post "/api/v1/events",
      params: {
        user_id: 999_999,
        event_type: "salon_detail_viewed",
        properties: {
          event_id: "evt-debug-failed-1",
          session_id: "session-debug-failed"
        }
      },
      as: :json

    get "/api/v1/debug/ingestion-attempts", params: { status: "failed", limit: 5 }, headers: debug_auth_headers

    assert_response :success
    assert_equal "failed", json_response["filters"]["status"]
    attempt = json_response["ingestion_attempts"].find { |candidate| candidate["event_id"] == "evt-debug-failed-1" }
    refute_nil attempt
    assert_equal "not_found", attempt["failure_type"]
    assert_equal 999_999, attempt["metadata"]["attempted_user_id"]
  end

  def test_debug_endpoints_require_bearer_token
    get "/api/v1/debug/ingestion-attempts"

    assert_response :unauthorized
    assert_equal "unauthorized", json_response["error"]
  end
end
