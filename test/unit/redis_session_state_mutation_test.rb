require_relative "../test_helper"

class RedisSessionStateMutationTest < Minitest::Test
  def test_builds_mutation_from_event
    event = sample_event(event_name: "service_added", properties: { "cart_value" => 200 })

    mutation = EngagementDecisionService::Domain::RedisSessionStateMutation.from_event(event)

    assert_equal "service_added", mutation.counter_event_name
    assert_equal "service_added", mutation.last_ten_member[:event_name]
    assert_equal 200, mutation.last_ten_member[:properties]["cart_value"]
  end
end
