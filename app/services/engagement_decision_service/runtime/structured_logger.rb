require "socket"

module EngagementDecisionService
  module Runtime
    module StructuredLogger
      module_function

      def info(event_name, payload = {})
        emit(:info, event_name, payload)
      end

      def warn(event_name, payload = {})
        emit(:warn, event_name, payload)
      end

      def error(event_name, payload = {})
        emit(:error, event_name, payload)
      end

      def emit(level, event_name, payload = {})
        logger = rails_logger
        return unless logger

        normalized_payload = normalize(payload)
        normalized_payload[:request_id] ||= normalized_payload[:correlation_id] if normalized_payload[:correlation_id]

        logger.public_send(level, base_payload(event_name).merge(normalized_payload).to_json)
      rescue StandardError
        nil
      end

      def rails_logger
        return @logger_override if defined?(@logger_override) && @logger_override
        return unless defined?(::Rails) && ::Rails.respond_to?(:logger)

        ::Rails.logger
      end

      def logger_override=(logger)
        @logger_override = logger
      end

      def clear_logger_override!
        @logger_override = nil
      end

      def context(
        correlation_id: nil,
        request: nil,
        user: nil,
        user_id: nil,
        event: nil,
        ingestion_id: nil,
        rule_id: nil,
        dispatch_key: nil,
        job_class: nil,
        **extra
      )
        payload = normalize(extra)

        payload[:correlation_id] = correlation_id if correlation_id
        payload[:request_id] ||= correlation_id if correlation_id
        payload[:user_id] ||= user_id_from(user, user_id)
        payload[:ingestion_id] ||= ingestion_id if ingestion_id
        payload[:rule_id] ||= rule_id if rule_id
        payload[:dispatch_key] ||= dispatch_key if dispatch_key
        payload[:job_class] ||= job_class if job_class

        merge_request_context(payload, request)
        merge_event_context(payload, event)

        payload.compact
      end

      def base_payload(event_name)
        {
          service: "engagement-decision-service",
          event: event_name.to_s,
          environment: current_environment,
          pid: Process.pid,
          hostname: current_hostname,
          timestamp: Time.now.utc.iso8601
        }
      end

      def normalize(payload)
        payload.each_with_object({}) do |(key, value), result|
          result[key] = normalize_value(value)
        end
      end

      def normalize_value(value)
        case value
        when NilClass, TrueClass, FalseClass, Numeric, String
          value
        when Symbol
          value.to_s
        when Time
          value.utc.iso8601
        when Hash
          normalize(value)
        when Array
          value.map { |entry| normalize_value(entry) }
        else
          value.to_s
        end
      end

      def merge_request_context(payload, request)
        return unless request

        payload[:request_id] ||= request.request_id if request.respond_to?(:request_id)
        payload[:http_method] ||= request.request_method if request.respond_to?(:request_method)
        payload[:path] ||= request.fullpath if request.respond_to?(:fullpath)
        payload[:remote_ip] ||= request.remote_ip if request.respond_to?(:remote_ip)
        payload[:user_agent] ||= request.user_agent if request.respond_to?(:user_agent)
      end

      def merge_event_context(payload, event)
        return unless event

        payload[:event_id] ||= safe_call(event, :event_id)
        payload[:event_type] ||= safe_call(event, :event_type) || safe_call(event, :event_name)
        payload[:session_id] ||= safe_call(event, :session_id)
        payload[:salon_id] ||= safe_call(event, :salon_id)
        payload[:service_id] ||= safe_call(event, :service_id)
        payload[:event_record_id] ||= safe_call(event, :id)
        payload[:ingestion_id] ||= safe_call(event, :ingestion_id)
      end

      def user_id_from(user, user_id)
        return user_id if user_id
        return unless user.respond_to?(:id)

        user.id
      end

      def safe_call(object, method_name)
        object.public_send(method_name) if object.respond_to?(method_name)
      end

      def current_environment
        return ::Rails.env.to_s if defined?(::Rails) && ::Rails.respond_to?(:env) && ::Rails.env

        ENV["RAILS_ENV"] || ENV["RACK_ENV"] || "unknown"
      end

      def current_hostname
        Socket.gethostname
      rescue StandardError
        nil
      end
    end
  end
end
