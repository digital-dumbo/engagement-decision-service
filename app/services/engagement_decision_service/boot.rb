module EngagementDecisionService
  class Boot
    def initialize(config:, postgres_connection:, redis_client:)
      @config = config
      @postgres_connection = postgres_connection
      @redis_client = redis_client
    end

    def build_app_state
      redis_keys = EngagementDecisionService::RedisKeySpace.new(config.redis_key_prefix)
      postgres_backend = EngagementDecisionService::Storage::Postgres.new(connection: postgres_connection)
      redis_backend = EngagementDecisionService::Storage::Redis.new(
        redis: redis_client,
        redis_keys: redis_keys,
        config: config
      )
      storage = EngagementDecisionService::Storage::StorageFacade.new(
        config: config,
        postgres_backend: postgres_backend,
        redis_backend: redis_backend
      )
      orchestrator = EngagementDecisionService::Application::EventIngestionOrchestrator.new(
        store: storage
      )
      ingestion_service = EngagementDecisionService::Services::EventIngestionService.new(
        orchestrator: orchestrator
      )
      mixpanel_dispatch_service = EngagementDecisionService::Services::MixpanelDispatchService.new(
        storage: storage,
        dry_run: config.mixpanel_dry_run
      )

      EngagementDecisionService::AppState.new(
        config: config,
        storage: storage,
        ingestion_service: ingestion_service,
        mixpanel_dispatch_service: mixpanel_dispatch_service
      )
    end

    private

    attr_reader :config, :postgres_connection, :redis_client
  end
end
