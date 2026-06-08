require_relative "../test_helper"

class EventIngestionOrchestratorTest < Minitest::Test
  class FakeStore
    attr_reader :persisted_events, :persisted_evaluations, :persisted_candidates, :persisted_dispatches

    def initialize(record_status:)
      @record_status = record_status
      @persisted_events = []
      @persisted_evaluations = []
      @persisted_candidates = []
      @persisted_dispatches = []
    end

    def persist_interaction_event(event, state_mutation)
      persisted_events << [event, state_mutation]
      EngagementDecisionService::Domain::IngestionRecord.new(
        ingestion_id: "ing-1",
        status: @record_status
      )
    end

    def load_session_hot_state(user_id, session_id)
      EngagementDecisionService::Api::SessionHotState.new(
        user_id: user_id,
        session_id: session_id,
        recent_window_events: [EngagementDecisionService::Api::InteractionEvent.new(
          event_id: "evt-x",
          event_name: "salon_detail_viewed",
          occurred_at: Time.now.utc,
          user_id: user_id,
          session_id: session_id,
          platform: "ios",
          screen_name: "salon_detail",
          salon_id: "salon-1",
          service_id: nil,
          properties: {}
        )],
        last_ten_events: []
      )
    end

    def persist_rule_evaluation(evaluation)
      persisted_evaluations << evaluation
    end

    def persist_notification_candidate(candidate)
      persisted_candidates << candidate
    end

    def build_mixpanel_dispatch(_event, ingestion_id, _hot_state, evaluations)
      EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
        ingestion_id: ingestion_id,
        dispatch_key: "mixpanel:#{ingestion_id}",
        payload: { evaluations: evaluations.map(&:rule_id) }
      )
    end

    def persist_mixpanel_dispatch(dispatch)
      persisted_dispatches << dispatch
    end
  end

  def test_persists_rules_and_dispatch_for_accepted_event
    store = FakeStore.new(record_status: EngagementDecisionService::Domain::IngestionStatus::ACCEPTED)
    orchestrator = EngagementDecisionService::Application::EventIngestionOrchestrator.new(store: store)

    record = orchestrator.ingest(sample_event)

    assert_equal "accepted", record.status
    assert_equal 2, store.persisted_evaluations.length
    assert_equal 1, store.persisted_dispatches.length
  end

  def test_skips_rule_persistence_for_duplicate_event
    store = FakeStore.new(record_status: EngagementDecisionService::Domain::IngestionStatus::DUPLICATE)
    orchestrator = EngagementDecisionService::Application::EventIngestionOrchestrator.new(store: store)

    record = orchestrator.ingest(sample_event)

    assert_equal "duplicate", record.status
    assert_equal 0, store.persisted_evaluations.length
    assert_equal 0, store.persisted_dispatches.length
  end
end
