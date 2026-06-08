module EngagementDecisionService
  module Services
    class MixpanelDispatchService
      def initialize(storage:, dry_run:)
        @storage = storage
        @dry_run = dry_run
      end

      def process_pending(limit)
        pending_dispatches = storage.load_pending_mixpanel_dispatches(limit)
        processed = pending_dispatches.map do |dispatch|
          result = deliver_dispatch(dispatch)
          if result[:ok]
            storage.mark_mixpanel_dispatch_sent(dispatch.dispatch_key)
            EngagementDecisionService::Api::MixpanelDispatchRunResult.new(
              dispatch_key: dispatch.dispatch_key,
              status: "sent",
              detail: result[:message]
            )
          else
            storage.mark_mixpanel_dispatch_failed(dispatch.dispatch_key, result[:message])
            EngagementDecisionService::Api::MixpanelDispatchRunResult.new(
              dispatch_key: dispatch.dispatch_key,
              status: "failed",
              detail: result[:message]
            )
          end
        end

        EngagementDecisionService::Api::MixpanelDispatchRunSummary.new(
          dry_run: dry_run,
          processed: processed
        )
      end

      private

      attr_reader :storage, :dry_run

      def deliver_dispatch(dispatch)
        if dry_run
          return { ok: true, message: "dry-run dispatched payload for #{dispatch.dispatch_key}" }
        end

        { ok: false, message: "mixpanel live delivery is not implemented yet; enable dry-run or add HTTP transport" }
      end
    end
  end
end
