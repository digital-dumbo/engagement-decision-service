Rails.application.routes.draw do
  get "/health", to: "engagement_decision_service/rails/health#show"

  scope "/api/v1", module: "api/v1" do
    post "/events", to: "events#create"

    scope "/debug", controller: "debug" do
      get "/session-hot-state/:user_id/:session_id", action: :session_hot_state
      get "/session-decisions/:session_id", action: :session_decisions
      get "/ingestion-attempts", action: :ingestion_attempts
      post "/mixpanel-dispatch/process/:limit", action: :process_mixpanel_dispatches
    end
  end
end
