module EngagementDecisionService
  module RulesEngine
    class Context
      PROGRESS_EVENT_TYPES = %w[
        proceed_to_next_clicked
        slot_selected
        booking_confirmed
        appointment_confirmed
      ].freeze

      attr_reader :user, :current_event, :event_history, :lookback

      def initialize(user:, current_event:, event_history: nil, lookback: 7 * 24 * 60 * 60)
        @user = user
        @current_event = current_event
        @lookback = lookback
        @event_history = event_history || load_event_history
      end

      def event_count(type, within:, session_id: nil, filters: {})
        matching_events(type, within: within, session_id: session_id, filters: filters).length
      end

      def matching_events(type = nil, within:, session_id: nil, filters: {})
        recent_events(within: within).select do |event|
          matches_event_type?(event, type) &&
            matches_session?(event, session_id) &&
            matches_filters?(event, filters)
        end
      end

      def sequence_occurred?(*types)
        target = types.map(&:to_s)
        history_types = event_history.map { |event| event.event_type.to_s }
        history_types.each_cons(target.size).any? { |window| window == target }
      end

      def last_event_of(type, session_id: nil)
        event_history.reverse.find do |event|
          event.event_type.to_s == type.to_s && matches_session?(event, session_id)
        end
      end

      def days_since_last(type, session_id: nil)
        event = last_event_of(type, session_id: session_id)
        return Float::INFINITY unless event

        (Time.now.utc - event.created_at) / 86_400.0
      end

      def progress_event_count(within:, session_id: nil)
        recent_events(within: within).count do |event|
          PROGRESS_EVENT_TYPES.include?(event.event_type.to_s) && matches_session?(event, session_id)
        end
      end

      def current_session_id
        if current_event.respond_to?(:session_id)
          current_event.session_id
        else
          current_event.properties[:session_id] || current_event.properties["session_id"]
        end
      end

      private

      def load_event_history
        return [] unless user.respond_to?(:user_events)

        relation = user.user_events
        if relation.respond_to?(:recent) && relation.respond_to?(:ordered)
          relation.recent(lookback).ordered.to_a
        else
          Array(relation).select { |event| event.created_at >= Time.now.utc - lookback }.sort_by(&:created_at)
        end
      end

      def recent_events(within:)
        cutoff = Time.now.utc - within
        event_history.select { |event| event.created_at >= cutoff }
      end

      def matches_event_type?(event, type)
        type.nil? || event.event_type.to_s == type.to_s
      end

      def matches_session?(event, session_id)
        return true if session_id.nil?

        event_session_id = if event.respond_to?(:session_id)
          event.session_id
        else
          event.properties[:session_id] || event.properties["session_id"]
        end

        event_session_id.to_s == session_id.to_s
      end

      def matches_filters?(event, filters)
        filters.all? do |key, expected|
          value = if event.respond_to?(key)
            event.public_send(key)
          elsif event.respond_to?(:properties)
            event.properties[key] || event.properties[key.to_s]
          end

          value == expected
        end
      end
    end
  end
end
