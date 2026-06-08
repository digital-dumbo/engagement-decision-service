module EngagementDecisionService
  module RulesEngine
    class Processor
      def initialize(
        user:,
        event:,
        correlation_id: nil,
        event_history: nil,
        rule_registry: RuleRegistry.instance,
        notification_log_model: nil,
        push_notification_job: nil,
        rule_evaluation_repository: nil,
        notification_candidate_repository: nil,
        mixpanel_dispatch_builder: nil,
        mixpanel_dispatch_repository: nil
      )
        @user = user
        @event = event
        @correlation_id = correlation_id
        @context = Context.new(user: user, current_event: event, event_history: event_history)
        @rule_registry = rule_registry
        @notification_log_model = notification_log_model || default_notification_log_model
        @push_notification_job = push_notification_job || default_push_notification_job
        @rule_evaluation_repository = rule_evaluation_repository
        @notification_candidate_repository = notification_candidate_repository
        @mixpanel_dispatch_builder = mixpanel_dispatch_builder || default_mixpanel_dispatch_builder
        @mixpanel_dispatch_repository = mixpanel_dispatch_repository
      end

      def call
        evaluations = []

        matching_rule_definitions.each do |definition|
          rule_match = definition.rule.evaluate(context)
          log_info(
            "rule_evaluated",
            event: event,
            user_id: inferred_user_id,
            ingestion_id: inferred_ingestion_id,
            rule_id: definition.name,
            matched: rule_match.matched,
            correlation_id: correlation_id
          )
          evaluation = build_rule_evaluation(definition, rule_match)
          persist_rule_evaluation(evaluation)
          evaluations << evaluation

          next unless rule_match.matched
          if on_cooldown?(definition)
            log_info(
              "rule_on_cooldown",
              event: event,
              user_id: inferred_user_id,
              ingestion_id: inferred_ingestion_id,
              rule_id: definition.name,
              correlation_id: correlation_id
            )
            next
          end

          candidate = build_notification_candidate(definition, rule_match)
          persist_notification_candidate(candidate)
          log_info(
            "notification_candidate_created",
            event: event,
            user_id: inferred_user_id,
            ingestion_id: inferred_ingestion_id,
            rule_id: definition.name,
            priority: candidate.priority,
            correlation_id: correlation_id
          )
          enqueue_notification(definition, candidate)
          log_notification(definition, candidate)
        end

        persist_mixpanel_dispatch(evaluations)
        log_info(
          "rules_processor_completed",
          event: event,
          user_id: inferred_user_id,
          ingestion_id: inferred_ingestion_id,
          matched_rules: evaluations.select(&:matched).map(&:rule_id),
          evaluation_count: evaluations.length,
          correlation_id: correlation_id
        )
        evaluations
      end

      private

      attr_reader :context, :correlation_id, :event, :mixpanel_dispatch_builder, :mixpanel_dispatch_repository,
        :notification_candidate_repository, :notification_log_model, :push_notification_job,
        :rule_evaluation_repository, :rule_registry, :user

      def matching_rule_definitions
        rule_registry.all
          .select { |definition| definition.rule.matches?(context) }
          .sort_by(&:priority)
      end

      def on_cooldown?(definition)
        return false unless notification_log_model&.respond_to?(:already_sent?)

        notification_log_model.already_sent?(user, definition.name, within: definition.cooldown)
      end

      def build_rule_evaluation(definition, rule_match)
        EngagementDecisionService::Domain::RuleEvaluationRecord.new(
          ingestion_id: inferred_ingestion_id,
          user_id: inferred_user_id,
          session_id: inferred_session_id,
          rule_id: definition.name,
          matched: rule_match.matched,
          decision_trace: rule_match.decision_trace,
          notification_candidate: nil
        )
      end

      def build_notification_candidate(definition, rule_match)
        payload = rule_match.notification_payload || {}
        EngagementDecisionService::Domain::NotificationCandidateRecord.new(
          ingestion_id: inferred_ingestion_id,
          user_id: inferred_user_id,
          session_id: inferred_session_id,
          rule_id: definition.name,
          title: payload[:title] || definition.notification[:title],
          body: payload[:body] || definition.notification[:body],
          template_variables: payload[:template_variables] || {},
          priority: payload[:priority] || "normal"
        )
      end

      def persist_rule_evaluation(evaluation)
        if rule_evaluation_repository
          rule_evaluation_repository.persist(evaluation)
          return
        end

        persist_rule_evaluation_with_model(evaluation)
      end

      def persist_notification_candidate(candidate)
        if notification_candidate_repository
          notification_candidate_repository.persist(candidate)
          return
        end

        persist_notification_candidate_with_model(candidate)
      end

      def enqueue_notification(definition, candidate)
        return unless push_notification_job&.respond_to?(:perform_later)

        push_notification_job.perform_later(
          user_id: inferred_user_id,
          rule_name: definition.name,
          correlation_id: correlation_id,
          payload: {
            title: candidate.title,
            body: candidate.body,
            template_variables: candidate.template_variables,
            priority: candidate.priority
          }
        )
        log_info(
          "notification_dispatch_enqueued",
          event: event,
          user_id: inferred_user_id,
          rule_id: definition.name,
          ingestion_id: inferred_ingestion_id,
          job_class: push_notification_job.to_s,
          correlation_id: correlation_id
        )
      end

      def log_notification(definition, candidate)
        return unless notification_log_model&.respond_to?(:create!)

        notification_log_model.create!(
          user: user,
          rule_name: definition.name,
          payload: {
            title: candidate.title,
            body: candidate.body,
            template_variables: candidate.template_variables,
            priority: candidate.priority
          }
        )
      end

      def persist_mixpanel_dispatch(evaluations)
        return unless mixpanel_dispatch_builder

        hot_state = EngagementDecisionService::Api::SessionHotState.new(
          user_id: inferred_user_id,
          session_id: inferred_session_id,
          last_ten_events: context.event_history.last(10),
          recent_window_events: context.matching_events(nil, within: 60, session_id: inferred_session_id)
        )
        dispatch = mixpanel_dispatch_builder.call(event, inferred_ingestion_id, hot_state, evaluations)
        if mixpanel_dispatch_repository
          mixpanel_dispatch_repository.persist(dispatch)
          log_info(
            "mixpanel_dispatch_persisted",
            event: event,
            user_id: inferred_user_id,
            dispatch_key: dispatch.dispatch_key,
            ingestion_id: dispatch.ingestion_id,
            matched_rules: evaluations.select(&:matched).map(&:rule_id),
            correlation_id: correlation_id
          )
          return
        end

        persist_mixpanel_dispatch_with_model(dispatch)
        log_info(
          "mixpanel_dispatch_persisted",
          event: event,
          user_id: inferred_user_id,
          dispatch_key: dispatch.dispatch_key,
          ingestion_id: dispatch.ingestion_id,
          matched_rules: evaluations.select(&:matched).map(&:rule_id),
          correlation_id: correlation_id
        )
      end

      def inferred_ingestion_id
        if event.respond_to?(:ingestion_id)
          event.ingestion_id
        else
          "ing_#{event.event_id}"
        end
      end

      def inferred_user_id
        event.respond_to?(:user_id) ? event.user_id : user.id
      end

      def inferred_session_id
        event.respond_to?(:session_id) ? event.session_id : event.properties[:session_id]
      end

      def persist_rule_evaluation_with_model(evaluation)
        return unless defined?(EngagementDecisionService::RuleEvaluation) &&
          EngagementDecisionService::RuleEvaluation.respond_to?(:create!)

        EngagementDecisionService::RuleEvaluation.create!(
          ingestion_id: evaluation.ingestion_id,
          user_id: evaluation.user_id,
          session_id: evaluation.session_id,
          rule_id: evaluation.rule_id,
          matched: evaluation.matched,
          decision_trace: evaluation.decision_trace
        )
      end

      def persist_notification_candidate_with_model(candidate)
        return unless defined?(EngagementDecisionService::NotificationCandidate) &&
          EngagementDecisionService::NotificationCandidate.respond_to?(:create!)

        EngagementDecisionService::NotificationCandidate.create!(
          ingestion_id: candidate.ingestion_id,
          user_id: candidate.user_id,
          session_id: candidate.session_id,
          rule_id: candidate.rule_id,
          title: candidate.title,
          body: candidate.body,
          template_variables: candidate.template_variables,
          priority: candidate.priority
        )
      end

      def persist_mixpanel_dispatch_with_model(dispatch)
        return unless defined?(EngagementDecisionService::MixpanelDispatch) &&
          EngagementDecisionService::MixpanelDispatch.respond_to?(:create!)

        record = EngagementDecisionService::MixpanelDispatch.find_or_initialize_by(
          dispatch_key: dispatch.dispatch_key
        )
        record.ingestion_id = dispatch.ingestion_id
        record.payload = dispatch.payload
        record.dispatch_status ||= "pending"
        record.attempt_count ||= 0
        record.save!
      end

      def default_notification_log_model
        return unless defined?(EngagementDecisionService::NotificationLog)

        model = EngagementDecisionService::NotificationLog
        model if model.respond_to?(:already_sent?) || model.respond_to?(:create!)
      end

      def default_push_notification_job
        return unless defined?(EngagementDecisionService::PushNotificationJob)

        job = EngagementDecisionService::PushNotificationJob
        job if job.respond_to?(:perform_later)
      end

      def default_mixpanel_dispatch_builder
        return unless defined?(EngagementDecisionService::Runtime::MixpanelPayloadBuilder)

        EngagementDecisionService::Runtime::MixpanelPayloadBuilder.new
      end

      def log_info(event_name, payload)
        EngagementDecisionService::Runtime::StructuredLogger.info(
          event_name,
          EngagementDecisionService::Runtime::StructuredLogger.context(**payload)
        )
      end
    end
  end
end
