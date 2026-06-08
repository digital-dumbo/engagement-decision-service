module EngagementDecisionService
  class AppState
    attr_reader :config, :storage, :ingestion_service, :mixpanel_dispatch_service

    def initialize(config:, storage:, ingestion_service:, mixpanel_dispatch_service:)
      @config = config
      @storage = storage
      @ingestion_service = ingestion_service
      @mixpanel_dispatch_service = mixpanel_dispatch_service
    end

    def to_h
      {
        config: config,
        storage: storage,
        ingestion_service: ingestion_service,
        mixpanel_dispatch_service: mixpanel_dispatch_service
      }
    end
  end
end
