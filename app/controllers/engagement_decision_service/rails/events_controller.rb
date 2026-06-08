module EngagementDecisionService
  module Rails
    class EventsController < ApplicationController
      def create
        log_info(
          "events_request_received",
          request: request,
          correlation_id: request.request_id,
          user_id: event_params[:user_id],
          event_type: event_params[:event_type],
          session_id: normalized_properties["session_id"] || normalized_properties[:session_id]
        )
        user = User.find(event_params.fetch(:user_id))
        event = EngagementDecisionService::TrackEventService.new(
          user: user,
          event_type: event_params.fetch(:event_type),
          properties: normalized_properties,
          correlation_id: request.request_id,
          request_metadata: request_metadata
        ).call

        log_info(
          "events_request_completed",
          request: request,
          correlation_id: request.request_id,
          user: user,
          event: event,
          duplicate: event.respond_to?(:duplicate_ingest?) && event.duplicate_ingest?
        )
        render json: {
          status: event.respond_to?(:duplicate_ingest?) && event.duplicate_ingest? ? "duplicate" : "ok",
          ingestion: serialize_ingestion(event),
          event: serialize_event(event)
        }, status: event.respond_to?(:duplicate_ingest?) && event.duplicate_ingest? ? :ok : :created
      rescue ActionController::ParameterMissing => error
        attempt = record_failed_ingestion(error, "bad_request")
        log_error("events_request_failed", request: request, correlation_id: request.request_id, error: error.message, failure_type: "bad_request")
        render json: { error: "bad_request", detail: error.message, ingestion: serialize_failed_ingestion(attempt) }, status: :bad_request
      rescue ActiveRecord::RecordNotFound
        attempt = record_failed_ingestion(StandardError.new("user not found"), "not_found")
        log_error("events_request_failed", request: request, correlation_id: request.request_id, error: "user not found", failure_type: "not_found")
        render json: { error: "not_found", detail: "user not found", ingestion: serialize_failed_ingestion(attempt) }, status: :not_found
      rescue StandardError => error
        attempt = record_failed_ingestion(error, error.class.to_s)
        log_error("events_request_failed", request: request, correlation_id: request.request_id, error: error.message, failure_type: error.class.to_s)
        render json: { error: "unprocessable_entity", detail: error.message, ingestion: serialize_failed_ingestion(attempt) }, status: :unprocessable_entity
      end

      private

      def event_params
        params.permit(:user_id, :event_type, properties: {})
      end

      def normalized_properties
        (event_params[:properties] || {}).to_h
      end

      def serialize_event(event)
        {
          id: event.id,
          event_id: event.respond_to?(:event_id) ? event.event_id : nil,
          event_type: event.event_type,
          user_id: event.user_id,
          session_id: event.session_id,
          salon_id: event.salon_id,
          service_id: event.service_id,
          properties: event.properties,
          created_at: event.created_at&.iso8601
        }
      end

      def serialize_ingestion(event)
        {
          status: event.respond_to?(:ingestion_status) && event.ingestion_status.present? ? event.ingestion_status : (event.respond_to?(:duplicate_ingest?) && event.duplicate_ingest? ? "duplicate" : "accepted"),
          attempt_id: event.respond_to?(:ingestion_attempt_id) ? event.ingestion_attempt_id : nil,
          correlation_id: request.request_id
        }
      end

      def serialize_failed_ingestion(attempt)
        {
          status: "failed",
          attempt_id: attempt&.id,
          correlation_id: request.request_id
        }
      end

      def record_failed_ingestion(error, failure_type)
        ingestion_attempt_recorder.record_failure(
          user_id: persistable_user_id,
          event_id: raw_properties["event_id"] || raw_properties[:event_id],
          event_type: params[:event_type],
          session_id: raw_properties["session_id"] || raw_properties[:session_id],
          correlation_id: request.request_id,
          request_metadata: failed_request_metadata,
          error: error,
          failure_type: failure_type
        )
      rescue StandardError
        nil
      end

      def raw_user_id
        value = params[:user_id]
        value.present? ? value.to_i : nil
      rescue StandardError
        nil
      end

      def raw_properties
        return {} unless params[:properties]
        return params[:properties].to_unsafe_h if params[:properties].respond_to?(:to_unsafe_h)
        return params[:properties].to_h if params[:properties].respond_to?(:to_h)

        {}
      end

      def request_metadata
        {
          request_method: request.request_method,
          request_path: request.fullpath,
          remote_ip: request.remote_ip,
          user_agent: request.user_agent,
          metadata: {
            controller: self.class.name
          }
        }
      end

      def failed_request_metadata
        metadata = request_metadata[:metadata].merge(attempted_user_id: raw_user_id)
        request_metadata.merge(metadata: metadata)
      end

      def persistable_user_id
        return nil unless raw_user_id
        return raw_user_id if User.exists?(raw_user_id)

        nil
      rescue StandardError
        nil
      end

      def ingestion_attempt_recorder
        @ingestion_attempt_recorder ||= EngagementDecisionService::IngestionAttemptRecorder.new
      end

      def log_info(event_name, payload)
        EngagementDecisionService::Runtime::StructuredLogger.info(event_name, trace_payload(payload))
      end

      def log_error(event_name, payload)
        EngagementDecisionService::Runtime::StructuredLogger.error(event_name, trace_payload(payload))
      end

      def trace_payload(payload)
        EngagementDecisionService::Runtime::StructuredLogger.context(**payload)
      end
    end
  end
end
