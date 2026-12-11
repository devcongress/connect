require "test_helper"
require "tmpdir"

class SqliteMaintenanceJobTest < ActiveJob::TestCase
  self.use_transactional_tests = false

  test "maintains configured SQLite databases without vacuuming busy databases or switching the primary connection" do
    original_pool = ActiveRecord::Base.connection_pool
    databases = %w[primary queue cache cable errors rails_pulse].to_h { |name| [name, ":memory:"] }

    statements = with_databases(databases) { maintenance_statements }

    assert_equal databases.keys, statements.fetch("PRAGMA optimize")
    assert_equal %w[primary errors rails_pulse], statements.fetch("VACUUM")
    assert_same original_pool, ActiveRecord::Base.connection_pool
  end

  test "skips an unconfigured database and continues past an unavailable database" do
    Dir.mktmpdir do |directory|
      # A directory cannot be opened as a SQLite database file.
      with_databases("queue" => directory, "rails_pulse" => ":memory:") do
        Rails.error.disable(SolidErrors::Subscriber) do
          report = assert_error_reported do
            statements = maintenance_statements
            assert_equal %w[queue rails_pulse], statements.fetch("PRAGMA optimize")
            assert_equal ["rails_pulse"], statements.fetch("VACUUM")
          end
          assert_equal "queue", report.context.fetch(:db)
          assert_equal "sqlite_maintenance", report.context.fetch(:action)
        end
      end
    end
  end

  private

  def with_databases(databases)
    original = ActiveRecord::Base.configurations
    config = databases.transform_values { |database| {adapter: "sqlite3", database:} }
    ActiveRecord::Base.configurations = {Rails.env => config}
    yield
  ensure
    ActiveRecord::Base.configurations = original
  end

  def maintenance_statements
    statements = Hash.new { |hash, key| hash[key] = [] }
    subscriber = lambda do |_name, _started, _finished, _id, payload|
      sql = payload[:sql]
      statements[sql] << payload.fetch(:connection).pool.db_config.name if ["PRAGMA optimize", "VACUUM"].include?(sql)
    end

    ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
      SqliteMaintenanceJob.perform_now
    end
    statements
  end
end
