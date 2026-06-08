module EngagementDecisionService
  module Rails
    class HealthController < ApplicationController
      def show
        render json: {
          status: "ok",
          service: "engagement-decision-service"
        }
      end
    end
  end
end
