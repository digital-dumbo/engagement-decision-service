require_relative "../test_helper"

class WorkflowIntegrationTest < Minitest::Test
  def test_full_ingestion_flow_persists_rule_decisions_candidates_and_dispatch
    storage, connection, _redis = build_storage_facade
    orchestrator = EngagementDecisionService::Application::EventIngestionOrchestrator.new(store: storage)
    service = EngagementDecisionService::Services::EventIngestionService.new(orchestrator: orchestrator)

    service.ingest(sample_event(event_id: "evt-1", event_name: "salon_detail_viewed", salon_id: "salon-1"))
    response = service.ingest(sample_event(event_id: "evt-2", event_name: "salon_detail_viewed", salon_id: "salon-1"))

    assert_equal "accepted", response.status
    assert_equal 4, connection.rule_evaluations.length
    assert_equal 1, connection.notification_candidates.length
    assert_equal 2, connection.mixpanel_dispatches.length
  end

  def test_debug_controllers_expose_hot_state_and_decisions
    config = build_config
    connection = FakeConnection.new
    redis = FakeRedis.new
    state = EngagementDecisionService::Boot.new(
      config: config,
      postgres_connection: connection,
      redis_client: redis
    ).build_app_state

    public_controller = EngagementDecisionService::PublicController.new(app_state: state.to_h)
    debug_controller = EngagementDecisionService::DebugController.new(app_state: state.to_h)

    public_controller.ingest_event(sample_event(event_id: "evt-3", event_name: "service_added", service_id: "svc-1"))

    hot_state = debug_controller.session_hot_state(user_id: "user-1", session_id: "session-1")
    decisions = debug_controller.session_decisions(session_id: "session-1")

    assert hot_state.last_ten_events.any?
    assert hot_state.recent_window_events.any?
    assert decisions.rule_evaluations.any?
  end

  def test_service_added_no_next_flow_persists_candidate_and_dispatch
    storage, connection, _redis = build_storage_facade
    orchestrator = EngagementDecisionService::Application::EventIngestionOrchestrator.new(store: storage)
    service = EngagementDecisionService::Services::EventIngestionService.new(orchestrator: orchestrator)

    response = service.ingest(
      sample_event(
        event_id: "evt-service-1",
        event_name: "service_added",
        salon_id: "salon-2",
        service_id: "svc-2",
        properties: { cart_value: 299 }
      )
    )

    assert_equal "accepted", response.status
    assert_equal 2, connection.rule_evaluations.length
    assert_equal 1, connection.notification_candidates.length
    assert_equal "service_added_no_next", connection.notification_candidates.first[:rule_id]
    assert_equal 1, connection.mixpanel_dispatches.length
  end
end
