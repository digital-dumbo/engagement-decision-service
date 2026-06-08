require_relative "../test_helper"

class TrackEventServiceTest < Minitest::Test
  FakeUser = Struct.new(:id, keyword_init: true)

  class FakeEventModel
    class << self
      attr_reader :created

      def reset!
        @created = []
        @records = {}
      end

      def create!(attributes)
        @created ||= []
        @records ||= {}
        event = Struct.new(:event_id, :event_type, :created_at, :session_id, :salon_id, :service_id, :properties, :user_id, :duplicate_ingest, :ingestion_attempt_id, :ingestion_status, keyword_init: true) do
          def duplicate_ingest?
            !!duplicate_ingest
          end
        end.new(
          event_id: attributes[:event_id],
          event_type: attributes[:event_type],
          created_at: Time.now.utc,
          session_id: attributes[:session_id],
          salon_id: attributes[:salon_id],
          service_id: attributes[:service_id],
          properties: attributes[:properties],
          user_id: attributes[:user_id]
        )
        @created << attributes
        @records[attributes[:event_id]] = event
        event
      end

      def find_by(event_id:)
        @records ||= {}
        record = @records[event_id]
        return unless record

        record.dup
      end
    end
  end

  class FakeEvaluateRulesJob
    class << self
      attr_reader :calls

      def reset!
        @calls = []
      end

      def perform_later(**payload)
        @calls ||= []
        @calls << payload
      end
    end
  end

  class FakeIngestionAttemptRecorder
    class << self
      attr_reader :success_calls

      def reset!
        @success_calls = []
      end

      def record_success(**payload)
        @success_calls ||= []
        @success_calls << payload
        payload[:event].ingestion_attempt_id = success_calls.length if payload[:event].respond_to?(:ingestion_attempt_id=)
        payload[:event].ingestion_status = payload[:status] if payload[:event].respond_to?(:ingestion_status=)
      end
    end
  end

  def setup
    FakeEventModel.reset!
    FakeEvaluateRulesJob.reset!
    FakeIngestionAttemptRecorder.reset!
  end

  def test_creates_event_and_enqueues_rule_evaluation
    user = FakeUser.new(id: 42)
    service = EngagementDecisionService::TrackEventService.new(
      user: user,
      event_type: "service_added",
      properties: { session_id: "session-1", salon_id: "salon-1" },
      correlation_id: "req-1",
      event_model: FakeEventModel,
      evaluate_rules_job: FakeEvaluateRulesJob,
      ingestion_attempt_recorder: FakeIngestionAttemptRecorder
    )

    event = service.call

    assert_equal 1, FakeEventModel.created.length
    assert_equal 1, FakeEvaluateRulesJob.calls.length
    assert_equal 1, FakeIngestionAttemptRecorder.success_calls.length
    assert_equal "service_added", event.event_type
    assert_equal "accepted", event.ingestion_status
    assert_equal "req-1", FakeEvaluateRulesJob.calls.first[:correlation_id]
  end

  def test_duplicate_event_does_not_enqueue_again
    user = FakeUser.new(id: 42)
    service = EngagementDecisionService::TrackEventService.new(
      user: user,
      event_type: "service_added",
      properties: { event_id: "evt-dup-1", session_id: "session-1", salon_id: "salon-1" },
      correlation_id: "req-2",
      event_model: FakeEventModel,
      evaluate_rules_job: FakeEvaluateRulesJob,
      ingestion_attempt_recorder: FakeIngestionAttemptRecorder
    )

    first_event = service.call
    second_event = service.call

    assert_equal 1, FakeEventModel.created.length
    assert_equal 1, FakeEvaluateRulesJob.calls.length
    assert_equal 2, FakeIngestionAttemptRecorder.success_calls.length
    refute first_event.duplicate_ingest?
    assert second_event.duplicate_ingest?
    assert_equal "duplicate", second_event.ingestion_status
  end
end
