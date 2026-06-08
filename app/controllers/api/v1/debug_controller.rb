module Api
  module V1
    class DebugController < EngagementDecisionService::Rails::DebugController
      def ingestion_attempts
        super
      end
    end
  end
end
