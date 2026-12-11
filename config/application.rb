require_relative "boot"

require "rails/all"

if Rails.env.test? && ENV["COVERAGE"] == "1"
  require "simplecov"

  SimpleCov.start "rails" do
    cover "{app,packages,lib}/**/*.rb"
    enable_coverage :branch
    group "Authentication", "app/rodauth/"
    group "Components", "app/components/"
    group "Constraints", "app/constraints/"
    group "Definitions", "app/definitions/"
    group "Forms", "app/forms/"
    group "Interactions", "app/interactions/"
    group "Open Graph Cards", "app/og_cards/"
    group "Packages", "packages"
    group "Policies", "app/policies/"
    group "Services", "app/services/"
    group "Structured Data", "app/structured_data/"
    group "Uploaders", "app/uploaders/"

    if ENV["CI"].present?
      coverage :line, maximum_missed: 0
      coverage :branch, maximum_missed: 0
    end
  end
end

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

require_relative "packages"

module DevRegistry
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks omniauth])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    config.mission_control.jobs.http_basic_auth_enabled = false
  end
end
