require "singleton"

module EngagementDecisionService
  module RulesEngine
    RuleDefinition = Struct.new(
      :rule,
      :name,
      :priority,
      :cooldown,
      :notification,
      keyword_init: true
    )

    class RuleRegistry
      include Singleton

      def all
        @all ||= [
          RuleDefinition.new(
            rule: Rules::RepeatSalonViewWithoutServiceAddRule.new,
            name: "repeat_salon_view_without_service_add",
            priority: 10,
            cooldown: 24 * 60 * 60,
            notification: {
              title: "Need help choosing a service?",
              body: "Popular first-time picks are ready for this salon. Complete your booking in a few taps."
            }
          ),
          RuleDefinition.new(
            rule: Rules::ServiceAddedNoNextRule.new,
            name: "service_added_no_next",
            priority: 20,
            cooldown: 24 * 60 * 60,
            notification: {
              title: "Your booking is almost complete",
              body: "Your selected service is saved. Choose a time slot to finish booking."
            }
          )
        ]
      end
    end
  end
end
