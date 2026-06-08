module EngagementDecisionService
  module Rails
    class DebugController < ApplicationController
      before_action :authorize_debug_request!

      def session_hot_state
        user_id = params.require(:user_id)
        session_id = params.require(:session_id)
        hot_state = ::Rails.application.config.x.engagement_decision_service
          .session_hot_state_loader
          .load(user_id: user_id, session_id: session_id)

        render json: {
          user_id: user_id.to_s,
          session_id: session_id.to_s,
          last_ten_events: hot_state.last_ten_events.map { |event| serialize_event(event) },
          recent_window_events: hot_state.recent_window_events.map { |event| serialize_event(event) }
        }
      rescue ActionController::ParameterMissing => error
        render json: { error: "bad_request", detail: error.message }, status: :bad_request
      end

      def session_decisions
        session_id = params.require(:session_id)

        render json: {
          session_id: session_id.to_s,
          rule_evaluations: EngagementDecisionService::RuleEvaluation.for_session(session_id).map do |evaluation|
            serialize_rule_evaluation(evaluation)
          end,
          notification_candidates: EngagementDecisionService::NotificationCandidate.for_session(session_id).map do |candidate|
            serialize_notification_candidate(candidate)
          end
        }
      rescue ActionController::ParameterMissing => error
        render json: { error: "bad_request", detail: error.message }, status: :bad_request
      end

      def process_mixpanel_dispatches
        limit = params.fetch(:limit, 10).to_i
        summary = ::Rails.application.config.x.engagement_decision_service
          .mixpanel_dispatch_service
          .process_pending(limit)

        render json: {
          dry_run: summary.dry_run,
          processed: summary.processed.map do |result|
            {
              dispatch_key: result.dispatch_key,
              status: result.status,
              detail: result.detail
            }
          end
        }
      end

      def ingestion_attempts
        render json: {
          filters: applied_ingestion_attempt_filters,
          ingestion_attempts: ingestion_attempt_scope.limit(normalized_limit).map do |attempt|
            serialize_ingestion_attempt(attempt)
          end
        }
      end

      private

      def authorize_debug_request!
        return if authorized_debug_request?

        render json: { error: "unauthorized", detail: "missing or invalid debug authorization token" }, status: :unauthorized
      end

      def authorized_debug_request?
        expected_token = configured_debug_auth_token
        return false if expected_token.blank?

        provided_token = bearer_token
        return false if provided_token.blank?
        return false unless provided_token.bytesize == expected_token.bytesize

        ActiveSupport::SecurityUtils.secure_compare(provided_token, expected_token)
      end

      def configured_debug_auth_token
        ::Rails.application.config.x.engagement_decision_service.debug_auth_token
      end

      def bearer_token
        authorization_header = request.headers["Authorization"].to_s
        scheme, token = authorization_header.split(" ", 2)
        return unless scheme&.casecmp("Bearer")&.zero?

        token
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

      def serialize_rule_evaluation(evaluation)
        {
          id: evaluation.id,
          ingestion_id: evaluation.ingestion_id,
          user_id: evaluation.user_id,
          session_id: evaluation.session_id,
          rule_id: evaluation.rule_id,
          matched: evaluation.matched,
          decision_trace: evaluation.decision_trace,
          created_at: evaluation.created_at&.iso8601
        }
      end

      def serialize_notification_candidate(candidate)
        {
          id: candidate.id,
          ingestion_id: candidate.ingestion_id,
          user_id: candidate.user_id,
          session_id: candidate.session_id,
          rule_id: candidate.rule_id,
          title: candidate.title,
          body: candidate.body,
          template_variables: candidate.template_variables,
          priority: candidate.priority,
          delivery_status: candidate.delivery_status,
          created_at: candidate.created_at&.iso8601
        }
      end

      def serialize_ingestion_attempt(attempt)
        {
          id: attempt.id,
          user_id: attempt.user_id,
          user_event_id: attempt.user_event_id,
          event_id: attempt.event_id,
          event_type: attempt.event_type,
          session_id: attempt.session_id,
          status: attempt.status,
          failure_type: attempt.failure_type,
          correlation_id: attempt.correlation_id,
          request_method: attempt.request_method,
          request_path: attempt.request_path,
          remote_ip: attempt.remote_ip,
          user_agent: attempt.user_agent,
          error_class: attempt.error_class,
          error_message: attempt.error_message,
          metadata: attempt.metadata,
          created_at: attempt.created_at&.iso8601
        }
      end

      def ingestion_attempt_scope
        scope = EngagementDecisionService::IngestionAttempt.recent
        scope = scope.for_event_id(params[:event_id]) if params[:event_id].present?
        scope = scope.for_correlation_id(params[:correlation_id]) if params[:correlation_id].present?
        scope = scope.for_session_id(params[:session_id]) if params[:session_id].present?
        scope = scope.with_status(params[:status]) if params[:status].present?
        scope
      end

      def normalized_limit
        requested_limit = params.fetch(:limit, 20).to_i
        return 20 if requested_limit <= 0

        [requested_limit, 100].min
      end

      def applied_ingestion_attempt_filters
        {
          event_id: params[:event_id],
          correlation_id: params[:correlation_id],
          session_id: params[:session_id],
          status: params[:status],
          limit: normalized_limit
        }.compact
      end
    end
  end
end
