require_relative "../rails_test_helper"

class BootTest < ActiveSupport::TestCase
  def test_application_boots
    assert_kind_of EngagementDecisionServiceApp::Application, Rails.application
    assert Rails.application.initialized?
  end

  def test_core_routes_are_registered
    health_route = Rails.application.routes.recognize_path("/health", method: :get)
    events_route = Rails.application.routes.recognize_path("/api/v1/events", method: :post)
    decisions_route = Rails.application.routes.recognize_path("/api/v1/debug/session-decisions/session-1", method: :get)

    assert_equal "engagement_decision_service/rails/health", health_route[:controller]
    assert_equal "api/v1/events", events_route[:controller]
    assert_equal "api/v1/debug", decisions_route[:controller]
  end
end
