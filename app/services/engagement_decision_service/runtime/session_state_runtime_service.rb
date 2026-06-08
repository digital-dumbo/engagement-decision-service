module EngagementDecisionService
  module Runtime
    class SessionStateRuntimeService
      def initialize(session_state_repository:)
        @session_state_repository = session_state_repository
      end

      def update_for_event(event)
        session_state_repository.update_all(
          event,
          EngagementDecisionService::Domain::RedisSessionStateMutation.from_event(event)
        )
      end

      private

      attr_reader :session_state_repository
    end
  end
end
