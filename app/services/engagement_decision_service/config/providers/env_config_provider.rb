module EngagementDecisionService
  module Config
    module Providers
      class EnvConfigProvider < ConfigProvider
        def fetch(key)
          ENV[key]
        end
      end
    end
  end
end
