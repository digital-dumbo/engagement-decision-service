module EngagementDecisionService
  module Api
    module V1
      class EventsController
        def initialize(track_event_service_class: EngagementDecisionService::TrackEventService)
          @track_event_service_class = track_event_service_class
        end

        def create(current_user:, params:)
          track_event_service_class.new(
            user: current_user,
            event_type: params.fetch(:event_type),
            properties: params[:properties] || {}
          ).call

          { status: "ok" }
        end

        private

        attr_reader :track_event_service_class
      end
    end
  end
end
