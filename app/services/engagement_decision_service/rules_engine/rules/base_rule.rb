module EngagementDecisionService
  module RulesEngine
    module Rules
      RuleMatch = Struct.new(
        :matched,
        :decision_trace,
        :notification_payload,
        keyword_init: true
      )

      class BaseRule
        attr_reader :name, :priority

        def initialize(name:, priority: 50)
          @name = name
          @priority = priority
        end

        def matches?(_context)
          raise NotImplementedError, "#{self.class} must implement #matches?"
        end

        def decision_trace(_context)
          {}
        end

        def notification_payload(_context)
          {}
        end

        def evaluate(context)
          matched = matches?(context)
          RuleMatch.new(
            matched: matched,
            decision_trace: decision_trace(context),
            notification_payload: matched ? notification_payload(context) : nil
          )
        end

        def &(other)
          AndRule.new(self, other)
        end

        def |(other)
          OrRule.new(self, other)
        end

        def !@
          NotRule.new(self)
        end
      end

      class AndRule < BaseRule
        def initialize(*rules)
          @rules = rules.flatten
          super(
            name: @rules.map(&:name).join(" AND "),
            priority: @rules.map(&:priority).min
          )
        end

        def matches?(context)
          @rules.all? { |rule| rule.matches?(context) }
        end

        def decision_trace(context)
          {
            operator: "and",
            rules: @rules.map { |rule| { name: rule.name, matched: rule.matches?(context) } }
          }
        end

        def notification_payload(context)
          payload_rule = @rules.reverse.find { |rule| rule.matches?(context) }
          payload_rule ? payload_rule.notification_payload(context) : {}
        end
      end

      class OrRule < BaseRule
        def initialize(*rules)
          @rules = rules.flatten
          super(
            name: @rules.map(&:name).join(" OR "),
            priority: @rules.map(&:priority).max
          )
        end

        def matches?(context)
          @rules.any? { |rule| rule.matches?(context) }
        end

        def decision_trace(context)
          {
            operator: "or",
            rules: @rules.map { |rule| { name: rule.name, matched: rule.matches?(context) } }
          }
        end

        def notification_payload(context)
          payload_rule = @rules.find { |rule| rule.matches?(context) }
          payload_rule ? payload_rule.notification_payload(context) : {}
        end
      end

      class NotRule < BaseRule
        def initialize(rule)
          @rule = rule
          super(name: "NOT #{@rule.name}", priority: @rule.priority)
        end

        def matches?(context)
          !@rule.matches?(context)
        end

        def decision_trace(context)
          {
            operator: "not",
            rule: @rule.name,
            matched: matches?(context)
          }
        end
      end
    end
  end
end
