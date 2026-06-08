module EngagementDecisionService
  module Routes
    class Router
      def self.draw
        PublicRoutes.draw.merge(DebugRoutes.draw)
      end
    end
  end
end
