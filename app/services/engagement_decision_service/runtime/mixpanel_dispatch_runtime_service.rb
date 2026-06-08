module EngagementDecisionService
  module Runtime
    class MixpanelDispatchRuntimeService
      def initialize(dry_run:)
        @dry_run = dry_run
      end

      def process_pending(limit)
        processed = EngagementDecisionService::MixpanelDispatch.pending.limit(limit.to_i).map do |dispatch|
          if dry_run
            dispatch.update!(
              dispatch_status: "sent",
              attempt_count: dispatch.attempt_count.to_i + 1,
              last_attempted_at: Time.current,
              last_error: nil
            )

            EngagementDecisionService::Api::MixpanelDispatchRunResult.new(
              dispatch_key: dispatch.dispatch_key,
              status: "sent",
              detail: "dry-run dispatched payload for #{dispatch.dispatch_key}"
            )
          else
            dispatch.update!(
              dispatch_status: "pending",
              attempt_count: dispatch.attempt_count.to_i + 1,
              last_attempted_at: Time.current,
              last_error: "mixpanel live delivery is not implemented yet; enable dry-run or add HTTP transport"
            )

            EngagementDecisionService::Api::MixpanelDispatchRunResult.new(
              dispatch_key: dispatch.dispatch_key,
              status: "failed",
              detail: dispatch.last_error
            )
          end
        end

        EngagementDecisionService::Runtime::StructuredLogger.info(
          "mixpanel_dispatch_batch_processed",
          EngagementDecisionService::Runtime::StructuredLogger.context(
            dry_run: dry_run,
            requested_limit: limit.to_i,
            processed_count: processed.length,
            statuses: processed.map(&:status),
            dispatch_keys: processed.map(&:dispatch_key)
          )
        )

        EngagementDecisionService::Api::MixpanelDispatchRunSummary.new(
          dry_run: dry_run,
          processed: processed
        )
      end

      private

      attr_reader :dry_run
    end
  end
end
