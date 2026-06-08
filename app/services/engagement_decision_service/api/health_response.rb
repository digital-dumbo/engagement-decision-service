module EngagementDecisionService
  module Api
    class HealthResponse < Struct.new(:status, :service, keyword_init: true)
      def to_h
        { status: status, service: service }
      end
    end
  end
end
