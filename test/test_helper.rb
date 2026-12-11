ENV["RAILS_ENV"] ||= "test"

if ENV["COVERAGE"] == "1"
  require "simplecov"

  SimpleCov.start "rails" do
    cover "{app,packages,lib}/**/*.rb"
    enable_coverage :branch
    group "Packages", "packages"
  end
end

require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

require "plutonium/testing"

Dir[File.expand_path("support/**/*.rb", __dir__)].each { |file| require file }
