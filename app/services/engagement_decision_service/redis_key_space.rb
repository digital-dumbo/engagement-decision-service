module EngagementDecisionService
  class RedisKeySpace
    def initialize(prefix)
      @prefix = prefix
    end

    def session_window(user_id, session_id)
      "#{prefix}/session_window/#{user_id}/#{session_id}"
    end

    def session_last_ten(user_id, session_id)
      "#{prefix}/session_last10/#{user_id}/#{session_id}"
    end

    def session_counters(user_id, session_id)
      "#{prefix}/session_counters/#{user_id}/#{session_id}"
    end

    def idle_timer(user_id, session_id, rule_id)
      "#{prefix}/idle_timer/#{user_id}/#{session_id}/#{rule_id}"
    end

    private

    attr_reader :prefix
  end
end
