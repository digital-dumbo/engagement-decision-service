module EngagementDecisionService
  module Config
    class ConfigLoader
      def initialize(provider)
        @provider = provider
      end

      def load
        AppConfig.new(
          bind_address: string("ANALYTICS_SERVICE_BIND", "0.0.0.0:8081"),
          postgres_url: string("ANALYTICS_SERVICE_POSTGRES_URL", "postgres://localhost/app_dazzle_analytics"),
          redis_url: string("ANALYTICS_SERVICE_REDIS_URL", "redis://127.0.0.1/"),
          redis_key_prefix: string("ANALYTICS_SERVICE_REDIS_KEY_PREFIX", "analytics"),
          session_window_ttl_seconds: integer("ANALYTICS_SERVICE_SESSION_WINDOW_TTL_SECONDS", 90),
          last_ten_ttl_seconds: integer("ANALYTICS_SERVICE_LAST_TEN_TTL_SECONDS", 300),
          session_counters_ttl_seconds: integer("ANALYTICS_SERVICE_SESSION_COUNTERS_TTL_SECONDS", 300),
          idle_timer_ttl_seconds: integer("ANALYTICS_SERVICE_IDLE_TIMER_TTL_SECONDS", 120),
          mixpanel_dry_run: boolean("ANALYTICS_SERVICE_MIXPANEL_DRY_RUN", true),
          debug_auth_token: string("ANALYTICS_SERVICE_DEBUG_AUTH_TOKEN", "engagement-decision-local-debug-token")
        )
      end

      private

      attr_reader :provider

      def string(key, default)
        provider.fetch(key) || default
      end

      def integer(key, default)
        raw = provider.fetch(key)
        raw.nil? ? default : raw.to_i
      end

      def boolean(key, default)
        raw = provider.fetch(key)
        return default if raw.nil?

        case raw.to_s.strip.downcase
        when "true", "1", "yes"
          true
        when "false", "0", "no"
          false
        else
          default
        end
      end
    end
  end
end
