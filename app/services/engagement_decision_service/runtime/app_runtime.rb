module EngagementDecisionService
  module Runtime
    class AppRuntime
      def initialize(config:, redis:, redis_keys:, session_state_repository:)
        @config = config
        @redis = redis
        @redis_keys = redis_keys
        @session_state_repository = session_state_repository
      end

      attr_reader :config, :redis, :redis_keys, :session_state_repository

      def self.build(config: nil, redis: nil)
        config ||= load_config
        redis ||= ::Redis.new(url: config.redis_url)
        redis_keys = EngagementDecisionService::RedisKeySpace.new(config.redis_key_prefix)
        session_state_repository = EngagementDecisionService::Repository::Redis::SessionStateRepository.new(
          redis: redis,
          redis_keys: redis_keys,
          last_ten_ttl_seconds: config.last_ten_ttl_seconds,
          session_window_ttl_seconds: config.session_window_ttl_seconds,
          session_counters_ttl_seconds: config.session_counters_ttl_seconds,
          idle_timer_ttl_seconds: config.idle_timer_ttl_seconds
        )

        new(
          config: config,
          redis: redis,
          redis_keys: redis_keys,
          session_state_repository: session_state_repository
        )
      end

      def self.load_config
        provider = EngagementDecisionService::Config::Providers::EnvConfigProvider.new
        EngagementDecisionService::Config::ConfigLoader.new(provider).load
      end
    end
  end
end
