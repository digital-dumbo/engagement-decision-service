require_relative "../test_helper"

class ConfigLoaderTest < Minitest::Test
  class FakeProvider < EngagementDecisionService::Config::ConfigProvider
    def initialize(values)
      @values = values
    end

    def fetch(key)
      @values[key]
    end
  end

  def test_loads_defaults_when_provider_has_no_values
    config = EngagementDecisionService::Config::ConfigLoader.new(FakeProvider.new({})).load

    assert_equal "0.0.0.0:8081", config.bind_address
    assert_equal "postgres://localhost/app_dazzle_analytics", config.postgres_url
    assert_equal "redis://127.0.0.1/", config.redis_url
    assert_equal "analytics", config.redis_key_prefix
    assert_equal 90, config.session_window_ttl_seconds
    assert_equal true, config.mixpanel_dry_run
  end

  def test_loads_provider_values
    provider = FakeProvider.new(
      "ANALYTICS_SERVICE_BIND" => "127.0.0.1:9000",
      "ANALYTICS_SERVICE_POSTGRES_URL" => "postgres://db/test",
      "ANALYTICS_SERVICE_MIXPANEL_DRY_RUN" => "false"
    )

    config = EngagementDecisionService::Config::ConfigLoader.new(provider).load

    assert_equal "127.0.0.1:9000", config.bind_address
    assert_equal "postgres://db/test", config.postgres_url
    assert_equal false, config.mixpanel_dry_run
  end
end
