module EngagementDecisionService
  module Storage
    class Redis
      attr_reader :session_state_repository

      def initialize(redis:, redis_keys:, config:)
        @session_state_repository = EngagementDecisionService::Repository::Redis::SessionStateRepository.new(
          redis: redis,
          redis_keys: redis_keys,
          last_ten_ttl_seconds: config.last_ten_ttl_seconds,
          session_window_ttl_seconds: config.session_window_ttl_seconds,
          session_counters_ttl_seconds: config.session_counters_ttl_seconds,
          idle_timer_ttl_seconds: config.idle_timer_ttl_seconds
        )
      end

      def ping
        session_state_repository.ping
      end
    end
  end
end
