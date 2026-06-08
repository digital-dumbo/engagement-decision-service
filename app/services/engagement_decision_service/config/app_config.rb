module EngagementDecisionService
  module Config
    class AppConfig
      ATTRIBUTES = [
        :bind_address,
        :postgres_url,
        :redis_url,
        :redis_key_prefix,
        :session_window_ttl_seconds,
        :last_ten_ttl_seconds,
        :session_counters_ttl_seconds,
        :idle_timer_ttl_seconds,
        :mixpanel_dry_run,
        :debug_auth_token
      ].freeze

      attr_reader(*ATTRIBUTES)

      def initialize(attributes)
        ATTRIBUTES.each do |attribute|
          instance_variable_set(:"@#{attribute}", attributes.fetch(attribute))
        end
      end

      def to_h
        ATTRIBUTES.each_with_object({}) do |attribute, result|
          result[attribute] = public_send(attribute)
        end
      end
    end
  end
end
