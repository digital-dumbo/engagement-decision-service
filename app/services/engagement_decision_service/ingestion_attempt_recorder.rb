module EngagementDecisionService
  class IngestionAttemptRecorder
    def initialize(model: nil)
      @model = model || default_model
    end

    def record_success(user:, event:, status:, correlation_id:, request_metadata: {})
      return unless model&.respond_to?(:create!)

      attempt = model.create!(
        user: user,
        user_id: user.id,
        user_event: event,
        user_event_id: safe_value(event, :id),
        event_id: safe_value(event, :event_id),
        event_type: safe_value(event, :event_type) || safe_value(event, :event_name),
        session_id: safe_value(event, :session_id),
        status: status.to_s,
        correlation_id: correlation_id,
        request_method: request_metadata[:request_method],
        request_path: request_metadata[:request_path],
        remote_ip: request_metadata[:remote_ip],
        user_agent: request_metadata[:user_agent],
        metadata: compact_metadata(request_metadata[:metadata] || {})
      )

      attach_attempt_metadata(event, attempt, status)
      attempt
    end

    def record_failure(
      user_id: nil,
      event_id: nil,
      event_type: nil,
      session_id: nil,
      correlation_id: nil,
      request_metadata: {},
      error: nil,
      failure_type:
    )
      return unless model&.respond_to?(:create!)

      model.create!(
        user_id: user_id,
        event_id: event_id,
        event_type: event_type,
        session_id: session_id,
        status: "failed",
        failure_type: failure_type.to_s,
        correlation_id: correlation_id,
        request_method: request_metadata[:request_method],
        request_path: request_metadata[:request_path],
        remote_ip: request_metadata[:remote_ip],
        user_agent: request_metadata[:user_agent],
        error_class: error&.class&.to_s,
        error_message: error&.message || error.to_s,
        metadata: compact_metadata(request_metadata[:metadata] || {})
      )
    end

    private

    attr_reader :model

    def default_model
      EngagementDecisionService::IngestionAttempt if defined?(EngagementDecisionService::IngestionAttempt)
    end

    def attach_attempt_metadata(event, attempt, status)
      event.ingestion_attempt_id = attempt.id if event.respond_to?(:ingestion_attempt_id=)
      event.ingestion_status = status.to_s if event.respond_to?(:ingestion_status=)
    end

    def safe_value(object, field)
      object.public_send(field) if object.respond_to?(field)
    end

    def compact_metadata(metadata)
      metadata.each_with_object({}) do |(key, value), result|
        result[key] = value unless value.nil?
      end
    end
  end
end
