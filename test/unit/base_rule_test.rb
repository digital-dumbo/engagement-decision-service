require_relative "../test_helper"

class BaseRuleTest < Minitest::Test
  class StaticRule < EngagementDecisionService::RulesEngine::Rules::BaseRule
    def initialize(name, matched)
      @matched = matched
      super(name: name, priority: 10)
    end

    def matches?(_context)
      @matched
    end
  end

  def test_and_rule_requires_all_rules_to_match
    composed = StaticRule.new("a", true) & StaticRule.new("b", false)

    assert_equal false, composed.matches?(Object.new)
  end

  def test_or_rule_requires_any_rule_to_match
    composed = StaticRule.new("a", false) | StaticRule.new("b", true)

    assert_equal true, composed.matches?(Object.new)
  end

  def test_not_rule_inverts_match
    composed = !StaticRule.new("a", false)

    assert_equal true, composed.matches?(Object.new)
  end
end
