module EngagementDecisionService
  class BaseJob < (defined?(ApplicationJob) ? ApplicationJob : Object)
    unless defined?(ApplicationJob)
      def self.perform_later(*args, **kwargs)
        new.perform(*args, **kwargs)
      end
    end
  end
end
