require_relative "../test_helper"

class RulesEngineProcessorTest < Minitest::Test
  FakeUser = Struct.new(:id, :user_events, keyword_init: true)
  FakeHistoryEvent = Struct.new(
    :event_type,
    :created_at,
    :session_id,
    :salon_id,
    :service_id,
    :properties,
    keyword_init: true
  )

  class FakeNotificationLog
    attr_reader :created

    def initialize(already_sent: false)
      @already_sent = already_sent
      @created = []
    end

    def already_sent?(_user, _rule_name, within:)
      @checked_within = within
      @already_sent
    end

    def create!(attributes)
      created << attributes
    end
  end

  class FakePushJob
    class << self
      attr_reader :payloads

      def reset!
        @payloads = []
      end

      def perform_later(**payload)
        @payloads ||= []
        @payloads << payload
      end
    end
  end

  class FakeRuleEvaluationRepository
    attr_reader :persisted

    def initialize
      @persisted = []
    end

    def persist(record)
      persisted << record
    end
  end

  class FakeNotificationCandidateRepository
    attr_reader :persisted

    def initialize
      @persisted = []
    end

    def persist(record)
      persisted << record
    end
  end

  class FakeMixpanelDispatchRepository
    attr_reader :persisted

    def initialize
      @persisted = []
    end

    def persist(record)
      persisted << record
    end
  end

  def setup
    FakePushJob.reset!
  end

  def test_processor_logs_and_enqueues_when_rule_matches
    now = Time.now.utc
    user = FakeUser.new(
      id: 1,
      user_events: [
        FakeHistoryEvent.new(event_type: "salon_detail_viewed", created_at: now - 30, session_id: "session-1", salon_id: "salon-1", properties: {}),
        FakeHistoryEvent.new(event_type: "salon_detail_viewed", created_at: now - 20, session_id: "session-1", salon_id: "salon-1", properties: {})
      ]
    )
    current_event = sample_event(event_name: "salon_detail_viewed", session_id: "session-1", salon_id: "salon-1")
    notification_log = FakeNotificationLog.new
    evaluation_repo = FakeRuleEvaluationRepository.new
    candidate_repo = FakeNotificationCandidateRepository.new
    dispatch_repo = FakeMixpanelDispatchRepository.new

    processor = EngagementDecisionService::RulesEngine::Processor.new(
      user: user,
      event: current_event,
      correlation_id: "req-processor-1",
      event_history: user.user_events,
      notification_log_model: notification_log,
      push_notification_job: FakePushJob,
      rule_evaluation_repository: evaluation_repo,
      notification_candidate_repository: candidate_repo,
      mixpanel_dispatch_builder: ->(event, ingestion_id, hot_state, evaluations) {
        EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
          ingestion_id: ingestion_id,
          dispatch_key: "mixpanel:#{ingestion_id}",
          payload: {
            event_name: event.event_name,
            last_ten_event_count: hot_state.last_ten_events.length,
            matched_rules: evaluations.select(&:matched).map(&:rule_id)
          }
        )
      },
      mixpanel_dispatch_repository: dispatch_repo
    )

    evaluations = processor.call

    assert_equal 1, evaluations.length
    assert_equal 1, evaluation_repo.persisted.length
    assert_equal 1, candidate_repo.persisted.length
    assert_equal 1, FakePushJob.payloads.length
    assert_equal 1, notification_log.created.length
    assert_equal 1, dispatch_repo.persisted.length
    assert_equal "req-processor-1", FakePushJob.payloads.first[:correlation_id]
  end

  def test_processor_respects_cooldown
    user = FakeUser.new(id: 1, user_events: [])
    current_event = sample_event(event_name: "service_added")
    notification_log = FakeNotificationLog.new(already_sent: true)
    evaluation_repo = FakeRuleEvaluationRepository.new
    candidate_repo = FakeNotificationCandidateRepository.new

    processor = EngagementDecisionService::RulesEngine::Processor.new(
      user: user,
      event: current_event,
      event_history: [FakeHistoryEvent.new(event_type: "service_added", created_at: Time.now.utc - 10, session_id: "session-1", salon_id: "salon-1", properties: {})],
      notification_log_model: notification_log,
      push_notification_job: FakePushJob,
      rule_evaluation_repository: evaluation_repo,
      notification_candidate_repository: candidate_repo
    )

    processor.call

    assert_equal 1, evaluation_repo.persisted.length
    assert_equal 0, candidate_repo.persisted.length
    assert_equal 0, FakePushJob.payloads.length
  end
end
