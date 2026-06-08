require "json"
require_relative "../test_helper"

class StructuredLoggerTest < Minitest::Test
  class FakeLogger
    attr_reader :entries

    def initialize
      @entries = []
    end

    def info(message)
      entries << JSON.parse(message)
    end

    def warn(message)
      entries << JSON.parse(message)
    end

    def error(message)
      entries << JSON.parse(message)
    end
  end

  FakeUser = Struct.new(:id, keyword_init: true)
  FakeEvent = Struct.new(
    :id,
    :event_id,
    :event_type,
    :session_id,
    :salon_id,
    :service_id,
    :ingestion_id,
    keyword_init: true
  )
  FakeRequest = Struct.new(
    :request_id,
    :request_method,
    :fullpath,
    :remote_ip,
    :user_agent,
    keyword_init: true
  )

  def setup
    @logger = FakeLogger.new
    EngagementDecisionService::Runtime::StructuredLogger.logger_override = @logger
  end

  def teardown
    EngagementDecisionService::Runtime::StructuredLogger.clear_logger_override!
  end

  def test_context_builds_shared_trace_envelope
    request = FakeRequest.new(
      request_id: "req-ctx-1",
      request_method: "POST",
      fullpath: "/api/v1/events",
      remote_ip: "127.0.0.1",
      user_agent: "curl/8.0"
    )
    user = FakeUser.new(id: 42)
    event = FakeEvent.new(
      id: 7,
      event_id: "evt-123",
      event_type: "service_added",
      session_id: "session-1",
      salon_id: "salon-1",
      service_id: "service-1",
      ingestion_id: "ing_evt-123"
    )

    payload = EngagementDecisionService::Runtime::StructuredLogger.context(
      correlation_id: "req-ctx-1",
      request: request,
      user: user,
      event: event,
      rule_id: "service_added_no_next",
      dispatch_key: "mixpanel:ing_evt-123",
      job_class: "EvaluateRulesJob",
      matched: true
    )

    assert_equal "req-ctx-1", payload[:correlation_id]
    assert_equal "req-ctx-1", payload[:request_id]
    assert_equal "POST", payload[:http_method]
    assert_equal "/api/v1/events", payload[:path]
    assert_equal "127.0.0.1", payload[:remote_ip]
    assert_equal "curl/8.0", payload[:user_agent]
    assert_equal 42, payload[:user_id]
    assert_equal "evt-123", payload[:event_id]
    assert_equal "service_added", payload[:event_type]
    assert_equal "session-1", payload[:session_id]
    assert_equal "salon-1", payload[:salon_id]
    assert_equal "service-1", payload[:service_id]
    assert_equal 7, payload[:event_record_id]
    assert_equal "ing_evt-123", payload[:ingestion_id]
    assert_equal "service_added_no_next", payload[:rule_id]
    assert_equal "mixpanel:ing_evt-123", payload[:dispatch_key]
    assert_equal "EvaluateRulesJob", payload[:job_class]
    assert_equal true, payload[:matched]
  end

  def test_emit_includes_base_fields_and_normalized_payload
    EngagementDecisionService::Runtime::StructuredLogger.info(
      "events_request_completed",
      correlation_id: "req-log-1",
      user_id: 7,
      duplicate: false
    )

    entry = @logger.entries.last

    assert_equal "engagement-decision-service", entry["service"]
    assert_equal "events_request_completed", entry["event"]
    assert_equal "req-log-1", entry["correlation_id"]
    assert_equal "req-log-1", entry["request_id"]
    assert_equal 7, entry["user_id"]
    assert_equal false, entry["duplicate"]
    refute_nil entry["timestamp"]
    refute_nil entry["pid"]
    refute_nil entry["environment"]
    refute_nil entry["hostname"]
  end
end
