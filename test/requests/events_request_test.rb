require_relative "../rails_test_helper"

class EventsRequestTest < ActionDispatch::IntegrationTest
  def test_creates_event_and_enqueues_rule_evaluation
    user = create_user

    assert_enqueued_with(job: EngagementDecisionService::EvaluateRulesJob) do
      post "/api/v1/events",
        params: {
          user_id: user.id,
          event_type: "salon_detail_viewed",
          properties: {
            event_id: "evt-request-1",
            session_id: "session-request-1",
            salon_id: "salon-request-1",
            platform: "ios",
            screen_name: "salon_detail"
          }
        },
        as: :json
    end

    assert_response :created
    assert_equal "ok", json_response["status"]
    assert_equal "accepted", json_response["ingestion"]["status"]
    refute_nil json_response["ingestion"]["attempt_id"]

    event = EngagementDecisionService::UserEvent.order(:id).last
    attempt = EngagementDecisionService::IngestionAttempt.order(:id).last
    assert_equal user.id, event.user_id
    assert_equal "salon_detail_viewed", event.event_type
    assert_equal "session-request-1", event.session_id
    assert_equal "accepted", attempt.status
    assert_equal event.id, attempt.user_event_id
  end

  def test_returns_not_found_for_unknown_user
    post "/api/v1/events",
      params: {
        user_id: 999_999,
        event_type: "salon_detail_viewed",
        properties: {
          event_id: "evt-request-missing",
          session_id: "session-missing"
        }
      },
      as: :json

    assert_response :not_found
    assert_equal "not_found", json_response["error"]
    assert_equal "failed", json_response["ingestion"]["status"]
    refute_nil json_response["ingestion"]["attempt_id"]
    attempt = EngagementDecisionService::IngestionAttempt.order(:id).last
    assert_equal "failed", attempt.status
    assert_equal "not_found", attempt.failure_type
    assert_nil attempt.user_id
    assert_equal 999_999, attempt.metadata["attempted_user_id"]
  end

  def test_duplicate_event_returns_existing_record_without_reenqueuing
    user = create_user

    post "/api/v1/events",
      params: {
        user_id: user.id,
        event_type: "salon_detail_viewed",
        properties: {
          event_id: "evt-request-duplicate",
          session_id: "session-request-duplicate",
          salon_id: "salon-request-duplicate",
          platform: "ios",
          screen_name: "salon_detail"
        }
      },
      as: :json

    assert_response :created
    created_record_id = json_response["event"]["id"]

    assert_no_enqueued_jobs do
      post "/api/v1/events",
        params: {
          user_id: user.id,
          event_type: "salon_detail_viewed",
          properties: {
            event_id: "evt-request-duplicate",
            session_id: "session-request-duplicate",
            salon_id: "salon-request-duplicate",
            platform: "ios",
            screen_name: "salon_detail"
          }
        },
        as: :json
    end

    assert_response :success
    assert_equal "duplicate", json_response["status"]
    assert_equal "duplicate", json_response["ingestion"]["status"]
    assert_equal created_record_id, json_response["event"]["id"]
    assert_equal 1, EngagementDecisionService::UserEvent.where(event_id: "evt-request-duplicate").count
    attempts = EngagementDecisionService::IngestionAttempt.where(event_id: "evt-request-duplicate").order(:id)
    assert_equal %w[accepted duplicate], attempts.pluck(:status)
  end
end
