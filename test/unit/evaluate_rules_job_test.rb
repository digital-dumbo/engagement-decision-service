require_relative "../test_helper"

class EvaluateRulesJobTest < Minitest::Test
  class FakeProcessor
    class << self
      attr_reader :calls

      def new(**args)
        @calls ||= []
        @calls << args
        instance = Object.new
        def instance.call
          true
        end
        instance
      end

      def reset!
        @calls = []
      end
    end
  end

  def setup
    FakeProcessor.reset!
  end

  def test_passes_dependencies_into_processor
    job = EngagementDecisionService::EvaluateRulesJob.new
    user = Struct.new(:id).new(1)
    event = Struct.new(:event_type).new("service_added")

    job.perform(user: user, event: event, event_history: [], correlation_id: "req-123", processor_class: FakeProcessor)

    assert_equal 1, FakeProcessor.calls.length
    assert_equal user, FakeProcessor.calls.first[:user]
    assert_equal event, FakeProcessor.calls.first[:event]
    assert_equal "req-123", FakeProcessor.calls.first[:correlation_id]
  end
end
