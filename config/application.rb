require_relative "boot"

require "logger"
require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

require_relative "../app/models/application_record"
require_relative "../app/jobs/application_job"
require_relative "../lib/engagement_decision_service"

module EngagementDecisionServiceApp
  class Application < Rails::Application
    config.load_defaults 6.0
    config.api_only = true

    config.eager_load = false if Rails.env.development? || Rails.env.test?
    config.active_job.queue_adapter = :sidekiq

    config.autoload_paths << Rails.root.join("app", "services")
    config.autoload_paths << Rails.root.join("app", "jobs")
    config.autoload_paths << Rails.root.join("app", "models")
    config.autoload_paths << Rails.root.join("lib")
  end
end
