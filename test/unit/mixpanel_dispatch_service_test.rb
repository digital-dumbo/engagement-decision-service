require_relative "../test_helper"

class MixpanelDispatchServiceTest < Minitest::Test
  class FakeStorage
    attr_reader :sent, :failed

    def initialize(dispatches)
      @dispatches = dispatches
      @sent = []
      @failed = []
    end

    def load_pending_mixpanel_dispatches(_limit)
      @dispatches
    end

    def mark_mixpanel_dispatch_sent(dispatch_key)
      sent << dispatch_key
    end

    def mark_mixpanel_dispatch_failed(dispatch_key, error_message)
      failed << [dispatch_key, error_message]
    end
  end

  def test_marks_sent_in_dry_run_mode
    dispatch = EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
      ingestion_id: "ing-1",
      dispatch_key: "mixpanel:ing-1",
      payload: {}
    )
    storage = FakeStorage.new([dispatch])
    service = EngagementDecisionService::Services::MixpanelDispatchService.new(
      storage: storage,
      dry_run: true
    )

    summary = service.process_pending(10)

    assert_equal true, summary.dry_run
    assert_equal ["mixpanel:ing-1"], storage.sent
    assert_equal "sent", summary.processed.first.status
  end

  def test_marks_failed_when_live_delivery_is_not_implemented
    dispatch = EngagementDecisionService::Domain::MixpanelDispatchRecord.new(
      ingestion_id: "ing-1",
      dispatch_key: "mixpanel:ing-1",
      payload: {}
    )
    storage = FakeStorage.new([dispatch])
    service = EngagementDecisionService::Services::MixpanelDispatchService.new(
      storage: storage,
      dry_run: false
    )

    summary = service.process_pending(10)

    assert_equal 1, storage.failed.length
    assert_equal "failed", summary.processed.first.status
  end
end
