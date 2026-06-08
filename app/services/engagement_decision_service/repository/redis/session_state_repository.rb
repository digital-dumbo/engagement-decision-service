module EngagementDecisionService
  module Repository
    module Redis
      class SessionStateRepository
        SERVICE_ADDED_NO_NEXT_RULE = "service_added_no_next".freeze
        TIMER_CLEAR_EVENTS = %w[
          proceed_to_next_clicked
          slot_selected
          booking_confirmed
          appointment_confirmed
          cart_cleared
          service_removed_all
        ].freeze

        def initialize(redis:, redis_keys:, last_ten_ttl_seconds:, session_window_ttl_seconds:, session_counters_ttl_seconds:, idle_timer_ttl_seconds:)
          @redis = redis
          @redis_keys = redis_keys
          @last_ten_ttl_seconds = last_ten_ttl_seconds
          @session_window_ttl_seconds = session_window_ttl_seconds
          @session_counters_ttl_seconds = session_counters_ttl_seconds
          @idle_timer_ttl_seconds = idle_timer_ttl_seconds
        end

        def ping
          redis.ping
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.redis(error)
        end

        def load_session_hot_state(user_id, session_id)
          last_ten_payloads = redis.lrange(redis_keys.session_last_ten(user_id, session_id), 0, 9)
          recent_window_payloads = redis.zrange(redis_keys.session_window(user_id, session_id), 0, -1)

          EngagementDecisionService::Api::SessionHotState.new(
            user_id: user_id,
            session_id: session_id,
            last_ten_events: deserialize_events(last_ten_payloads),
            recent_window_events: deserialize_events(recent_window_payloads)
          )
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.redis(error)
        end

        def update_all(event, state_mutation)
          update_session_window(event, state_mutation)
          update_last_ten_buffer(event, state_mutation)
          update_session_counters(event, state_mutation)
          update_idle_timers(event, state_mutation)
        end

        private

        attr_reader :redis, :redis_keys, :last_ten_ttl_seconds, :session_window_ttl_seconds,
          :session_counters_ttl_seconds, :idle_timer_ttl_seconds

        def update_idle_timers(event, state_mutation)
          key = redis_keys.idle_timer(event.user_id, event.session_id, SERVICE_ADDED_NO_NEXT_RULE)

          if event.event_name == "service_added"
            payload = {
              rule_id: SERVICE_ADDED_NO_NEXT_RULE,
              event_name: event.event_name,
              event_id: event.event_id,
              occurred_at: event.occurred_at.iso8601,
              user_id: event.user_id,
              session_id: event.session_id,
              salon_id: event.salon_id,
              service_id: event.service_id,
              properties: state_mutation.last_ten_member[:properties]
            }
            redis.setex(key, idle_timer_ttl_seconds, JSON.dump(payload))
            return
          end

          redis.del(key) if TIMER_CLEAR_EVENTS.include?(event.event_name)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.redis(error)
        end

        def update_session_counters(event, state_mutation)
          key = redis_keys.session_counters(event.user_id, event.session_id)
          session_counter_fields(event, state_mutation).each do |field|
            redis.hincrby(key, field, 1)
          end
          redis.expire(key, session_counters_ttl_seconds)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.redis(error)
        end

        def update_session_window(event, state_mutation)
          key = redis_keys.session_window(event.user_id, event.session_id)
          score = (event.occurred_at.to_f * 1000).to_i
          cutoff_score = score - 60_000

          redis.zadd(key, score, JSON.dump(state_mutation.session_window_member))
          redis.zremrangebyscore(key, "-inf", cutoff_score)
          redis.expire(key, session_window_ttl_seconds)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.redis(error)
        end

        def update_last_ten_buffer(event, state_mutation)
          key = redis_keys.session_last_ten(event.user_id, event.session_id)
          redis.lpush(key, JSON.dump(state_mutation.last_ten_member))
          redis.ltrim(key, 0, 9)
          redis.expire(key, last_ten_ttl_seconds)
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.redis(error)
        end

        def deserialize_events(payloads)
          Array(payloads).map do |payload|
            row = JSON.parse(payload.to_s)
            EngagementDecisionService::Api::InteractionEvent.new(
              event_id: row.fetch("event_id"),
              event_name: row.fetch("event_name"),
              occurred_at: row.fetch("occurred_at"),
              user_id: row.fetch("user_id"),
              session_id: row.fetch("session_id"),
              platform: row.fetch("platform"),
              screen_name: row.fetch("screen_name"),
              salon_id: row["salon_id"],
              service_id: row["service_id"],
              properties: row["properties"] || {}
            )
          end
        rescue StandardError => error
          raise EngagementDecisionService::StorageError.serialization(error)
        end

        def session_counter_fields(event, state_mutation)
          fields = [
            "all_events",
            "event:#{state_mutation.counter_event_name}"
          ]

          if event.event_name == "salon_detail_viewed"
            fields << "salon_detail_views_total"
            fields << "salon_detail_viewed:salon:#{event.salon_id}" if event.salon_id
          end

          if event.event_name == "service_added"
            fields << "service_added_total"
            fields << "service_added:salon:#{event.salon_id}" if event.salon_id
          end

          fields
        end
      end
    end
  end
end
