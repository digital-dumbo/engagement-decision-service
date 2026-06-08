module EngagementDecisionService
  module Config
    class ConfigProvider
      def fetch(_key)
        raise NotImplementedError, "config provider must implement #fetch"
      end
    end
  end
end
