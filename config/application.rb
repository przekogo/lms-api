require_relative "boot"
require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "active_job/railtie"
require "action_mailer/railtie"

Bundler.require(*Rails.groups)

module Library
  class Application < Rails::Application
    config.load_defaults 8.1
    config.api_only = true
    config.active_job.queue_adapter = Rails.env.test? ? :test : :solid_queue
    config.solid_queue.connects_to = { database: { writing: :queue } }
    config.action_mailer.logger = nil
    config.active_record.schema_format = :sql
    config.time_zone = ENV.fetch("LIBRARY_TIME_ZONE", "Europe/Warsaw")
    config.eager_load = Rails.env.production?
    config.enable_reloading = Rails.env.development?
    config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new($stdout))
    config.log_tags = [:request_id]
    config.log_level = :info if Rails.env.production?
    config.filter_parameters += %i[card_number email full_name]
  end
end
