require_relative "../test_helper"

class RouterTest < Minitest::Test
  def test_combines_public_and_debug_routes
    routes = EngagementDecisionService::Routes::Router.draw

    assert routes.key?("GET /health")
    assert routes.key?("POST /v1/events")
    assert routes.key?("GET /v1/debug/session-decisions/:session_id")
  end
end
