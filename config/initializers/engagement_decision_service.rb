runtime = EngagementDecisionService::Runtime::AppRuntime.build

Rails.application.config.x.engagement_decision_service = ActiveSupport::OrderedOptions.new
Rails.application.config.x.engagement_decision_service.runtime = runtime
Rails.application.config.x.engagement_decision_service.session_state_service =
  EngagementDecisionService::Runtime::SessionStateRuntimeService.new(
    session_state_repository: runtime.session_state_repository
  )
Rails.application.config.x.engagement_decision_service.session_hot_state_loader =
  EngagementDecisionService::Runtime::SessionHotStateLoader.new(
    session_state_repository: runtime.session_state_repository
  )
Rails.application.config.x.engagement_decision_service.mixpanel_dispatch_service =
  EngagementDecisionService::Runtime::MixpanelDispatchRuntimeService.new(
    dry_run: runtime.config.mixpanel_dry_run
  )
