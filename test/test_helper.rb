require "minitest/autorun"
require_relative "../lib/engagement_decision_service"

module EngagementDecisionService
  module TestSupport
    class FakeConnection
      attr_reader :interaction_events, :rule_evaluations, :notification_candidates, :mixpanel_dispatches

      def initialize
        @interaction_events = []
        @rule_evaluations = []
        @notification_candidates = []
        @mixpanel_dispatches = []
      end

      def ping
        true
      end

      def insert_interaction_event(ingestion_id, event)
        return false if interaction_events.any? { |row| row[:event_id] == event.event_id }

        interaction_events << event.to_h.merge(ingestion_id: ingestion_id)
        true
      end

      def find_ingestion_id_by_event_id(event_id)
        row = interaction_events.find { |candidate| candidate[:event_id] == event_id }
        row && row[:ingestion_id]
      end

      def last_ten_interaction_events(user_id, session_id)
        interaction_events
          .select { |row| row[:user_id] == user_id && row[:session_id] == session_id }
          .sort_by { |row| row[:occurred_at] }
          .reverse
          .first(10)
      end

      def recent_interaction_events(user_id, session_id, seconds)
        cutoff = Time.now.utc - seconds
        interaction_events
          .select do |row|
            row[:user_id] == user_id &&
              row[:session_id] == session_id &&
              row[:occurred_at] >= cutoff
          end
          .sort_by { |row| row[:occurred_at] }
      end

      def insert_rule_evaluation(evaluation)
        rule_evaluations << {
          ingestion_id: evaluation.ingestion_id,
          user_id: evaluation.user_id,
          session_id: evaluation.session_id,
          rule_id: evaluation.rule_id,
          matched: evaluation.matched,
          decision_trace: evaluation.decision_trace
        }
        true
      end

      def rule_evaluations_for_session(session_id)
        rule_evaluations.select { |row| row[:session_id] == session_id }.reverse
      end

      def insert_notification_candidate(candidate)
        notification_candidates << {
          ingestion_id: candidate.ingestion_id,
          user_id: candidate.user_id,
          session_id: candidate.session_id,
          rule_id: candidate.rule_id,
          title: candidate.title,
          body: candidate.body,
          template_variables: candidate.template_variables,
          priority: candidate.priority
        }
        true
      end

      def notification_candidates_for_session(session_id)
        notification_candidates.select { |row| row[:session_id] == session_id }.reverse
      end

      def insert_mixpanel_dispatch(dispatch)
        return false if mixpanel_dispatches.any? { |row| row[:dispatch_key] == dispatch.dispatch_key }

        mixpanel_dispatches << {
          ingestion_id: dispatch.ingestion_id,
          dispatch_key: dispatch.dispatch_key,
          payload: dispatch.payload,
          dispatch_status: "pending",
          attempt_count: 0,
          last_error: nil
        }
        true
      end

      def pending_mixpanel_dispatches(limit)
        mixpanel_dispatches
          .select { |row| row[:dispatch_status] == "pending" }
          .first(limit)
      end

      def mark_mixpanel_dispatch_sent(dispatch_key)
        row = mixpanel_dispatches.find { |candidate| candidate[:dispatch_key] == dispatch_key }
        row[:dispatch_status] = "sent"
        row[:attempt_count] += 1
        row[:last_error] = nil
      end

      def mark_mixpanel_dispatch_failed(dispatch_key, error_message)
        row = mixpanel_dispatches.find { |candidate| candidate[:dispatch_key] == dispatch_key }
        row[:dispatch_status] = "pending"
        row[:attempt_count] += 1
        row[:last_error] = error_message
      end
    end

    class FakeRedis
      def initialize
        @lists = Hash.new { |hash, key| hash[key] = [] }
        @sorted_sets = Hash.new { |hash, key| hash[key] = [] }
        @hashes = Hash.new { |hash, key| hash[key] = Hash.new(0) }
        @strings = {}
        @expires = {}
      end

      attr_reader :lists, :sorted_sets, :hashes, :strings, :expires

      def ping
        "PONG"
      end

      def lrange(key, start_index, end_index)
        list = lists[key]
        normalized_end = end_index == -1 ? list.length - 1 : end_index
        list[start_index..normalized_end] || []
      end

      def zrange(key, start_index, end_index)
        list = sorted_sets[key].sort_by { |entry| entry[:score] }.map { |entry| entry[:member] }
        normalized_end = end_index == -1 ? list.length - 1 : end_index
        list[start_index..normalized_end] || []
      end

      def lpush(key, member)
        lists[key].unshift(member)
      end

      def ltrim(key, start_index, end_index)
        lists[key] = lists[key][start_index..end_index] || []
      end

      def expire(key, ttl)
        expires[key] = ttl
      end

      def zadd(key, score, member)
        sorted_sets[key] << { score: score, member: member }
      end

      def zremrangebyscore(key, min_score, max_score)
        min_value = min_score == "-inf" ? -Float::INFINITY : min_score.to_i
        max_value = max_score.to_i
        sorted_sets[key] = sorted_sets[key].reject do |entry|
          entry[:score] >= min_value && entry[:score] <= max_value
        end
      end

      def hincrby(key, field, amount)
        hashes[key][field] += amount
      end

      def setex(key, ttl, value)
        strings[key] = value
        expires[key] = ttl
      end

      def del(key)
        strings.delete(key)
        true
      end
    end

    def build_config(overrides = {})
      defaults = {
        bind_address: "0.0.0.0:8081",
        postgres_url: "postgres://localhost/app_dazzle_analytics",
        redis_url: "redis://127.0.0.1/",
        redis_key_prefix: "analytics",
        session_window_ttl_seconds: 90,
        last_ten_ttl_seconds: 300,
        session_counters_ttl_seconds: 300,
        idle_timer_ttl_seconds: 120,
        mixpanel_dry_run: true,
        debug_auth_token: "test-debug-token"
      }

      EngagementDecisionService::Config::AppConfig.new(defaults.merge(overrides))
    end

    def build_storage_facade(connection: FakeConnection.new, redis: FakeRedis.new, config: build_config)
      redis_keys = EngagementDecisionService::RedisKeySpace.new(config.redis_key_prefix)
      postgres_backend = EngagementDecisionService::Storage::Postgres.new(connection: connection)
      redis_backend = EngagementDecisionService::Storage::Redis.new(
        redis: redis,
        redis_keys: redis_keys,
        config: config
      )

      [
        EngagementDecisionService::Storage::StorageFacade.new(
          config: config,
          postgres_backend: postgres_backend,
          redis_backend: redis_backend
        ),
        connection,
        redis
      ]
    end

    def sample_event(attributes = {})
      defaults = {
        event_id: "evt_1",
        event_name: "salon_detail_viewed",
        occurred_at: Time.now.utc,
        user_id: "user-1",
        session_id: "session-1",
        platform: "ios",
        screen_name: "salon_detail",
        salon_id: "salon-1",
        service_id: nil,
        properties: {}
      }

      EngagementDecisionService::Api::InteractionEvent.new(defaults.merge(attributes))
    end
  end
end

class Minitest::Test
  include EngagementDecisionService::TestSupport
end
