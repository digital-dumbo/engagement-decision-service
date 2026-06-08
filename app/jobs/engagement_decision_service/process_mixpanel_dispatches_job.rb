module EngagementDecisionService
  class ProcessMixpanelDispatchesJob < BaseJob
    queue_as :mixpanel if respond_to?(:queue_as)

    def perform(limit: 100, dispatch_service: default_dispatch_service)
      dispatch_service.process_pending(limit)
    end

    private

    def default_dispatch_service
      return unless defined?(::Rails) && ::Rails.application&.config&.x&.engagement_decision_service

      ::Rails.application.config.x.engagement_decision_service.mixpanel_dispatch_service
    end
  end
end
