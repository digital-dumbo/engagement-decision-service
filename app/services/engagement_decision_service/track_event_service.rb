require "securerandom"

module EngagementDecisionService
  class TrackEventService
    def initialize(
      user:,
      event_type:,
      properties: {},
      correlation_id: nil,
      request_metadata: {},
      event_model: nil,
      evaluate_rules_job: nil,
      ingestion_attempt_recorder: nil
    )
      @user = user
      @event_type = event_type
      @properties = properties || {}
      @correlation_id = correlation_id
      @request_metadata = request_metadata || {}
      @event_model = event_model || default_event_model
      @evaluate_rules_job = evaluate_rules_job || default_evaluate_rules_job
      @ingestion_attempt_recorder = ingestion_attempt_recorder || default_ingestion_attempt_recorder
    end

    def call
      raise ArgumentError, "event_model must respond to create!" unless event_model&.respond_to?(:create!)
      raise ArgumentError, "evaluate_rules_job must respond to perform_later" unless evaluate_rules_job&.respond_to?(:perform_later)

      existing_event = find_existing_event
      if existing_event
        mark_duplicate(existing_event)
        record_ingestion_success(existing_event, status: "duplicate")
        log_info(
          "duplicate_event_detected",
          user: user,
          event: existing_event,
          correlation_id: correlation_id
        )
        return existing_event
      end

      event = event_model.create!(
        event_id: external_event_id,
        user: user,
        user_id: user.id,
        event_type: event_type,
        session_id: properties[:session_id] || properties["session_id"],
        salon_id: properties[:salon_id] || properties["salon_id"],
        service_id: properties[:service_id] || properties["service_id"],
        properties: properties
      )

      record_ingestion_success(event, status: "accepted")

      log_info(
        "event_persisted",
        user: user,
        event: event,
        correlation_id: correlation_id
      )

      update_runtime_session_state(event)
      log_info(
        "session_state_updated",
        user: user,
        event: event,
        correlation_id: correlation_id
      )
      evaluate_rules_job.perform_later(user: user, event: event, correlation_id: correlation_id)
      log_info(
        "rule_evaluation_enqueued",
        user: user,
        event: event,
        job_class: evaluate_rules_job.to_s,
        correlation_id: correlation_id
      )
      event
    end

    private

    attr_reader :correlation_id, :event_model, :evaluate_rules_job, :event_type, :ingestion_attempt_recorder,
      :properties, :request_metadata, :user

    def external_event_id
      @external_event_id ||= properties[:event_id] || properties["event_id"] || SecureRandom.uuid
    end

    def default_event_model
      EngagementDecisionService::UserEvent if defined?(EngagementDecisionService::UserEvent)
    end

    def default_evaluate_rules_job
      EngagementDecisionService::EvaluateRulesJob if defined?(EngagementDecisionService::EvaluateRulesJob)
    end

    def default_ingestion_attempt_recorder
      return unless defined?(EngagementDecisionService::IngestionAttemptRecorder)

      EngagementDecisionService::IngestionAttemptRecorder.new
    end

    def update_runtime_session_state(event)
      return unless defined?(::Rails) && ::Rails.application&.config&.x&.engagement_decision_service

      service = ::Rails.application.config.x.engagement_decision_service.session_state_service
      service&.update_for_event(event)
    end

    def find_existing_event
      return unless event_model.respond_to?(:find_by)

      event_model.find_by(event_id: external_event_id)
    end

    def mark_duplicate(event)
      event.duplicate_ingest = true if event.respond_to?(:duplicate_ingest=)
    end

    def record_ingestion_success(event, status:)
      return unless ingestion_attempt_recorder

      ingestion_attempt_recorder.record_success(
        user: user,
        event: event,
        status: status,
        correlation_id: correlation_id,
        request_metadata: request_metadata
      )
    end

    def log_info(event_name, payload)
      EngagementDecisionService::Runtime::StructuredLogger.info(
        event_name,
        EngagementDecisionService::Runtime::StructuredLogger.context(**payload)
      )
    end
  end
end
