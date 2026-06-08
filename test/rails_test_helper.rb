ENV["RAILS_ENV"] ||= "test"

require_relative "../config/environment"
require "rails/test_help"
require "active_job/test_helper"

module EngagementDecisionService
  module TestSupport
    class NullSessionStateService
      def update_for_event(_event)
        true
      end
    end

    class NullMixpanelDispatchService
      def process_pending(_limit)
        EngagementDecisionService::Api::MixpanelDispatchRunSummary.new(
          dry_run: true,
          processed: []
        )
      end
    end

    class DatabaseBackedSessionHotStateLoader
      def load(user_id:, session_id:)
        scope = EngagementDecisionService::UserEvent.where(user_id: user_id, session_id: session_id)

        EngagementDecisionService::Api::SessionHotState.new(
          user_id: user_id.to_s,
          session_id: session_id.to_s,
          last_ten_events: scope.order(created_at: :desc).limit(10).to_a,
          recent_window_events: scope.where("created_at >= ?", 60.seconds.ago).order(created_at: :asc).to_a
        )
      end
    end
  end
end

class ActiveSupport::TestCase
  include ActiveJob::TestHelper

  self.use_transactional_tests = true

  setup do
    ActiveJob::Base.queue_adapter = :test
    clear_enqueued_jobs
    clear_performed_jobs

    runtime_config = Rails.application.config.x.engagement_decision_service
    runtime_config.session_state_service = EngagementDecisionService::TestSupport::NullSessionStateService.new
    runtime_config.session_hot_state_loader = EngagementDecisionService::TestSupport::DatabaseBackedSessionHotStateLoader.new
    runtime_config.mixpanel_dispatch_service = EngagementDecisionService::TestSupport::NullMixpanelDispatchService.new
    runtime_config.debug_auth_token = "test-debug-token"
  end

  def create_user(email: "user-#{SecureRandom.hex(4)}@example.com", name: "Test User")
    User.create!(email: email, name: name)
  end
end

class ActionDispatch::IntegrationTest
  def json_response
    JSON.parse(response.body)
  end

  def debug_auth_headers(token: "test-debug-token")
    { "Authorization" => "Bearer #{token}" }
  end
end
