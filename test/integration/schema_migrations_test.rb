require "test_helper"

class SchemaMigrationsTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "replaying the primary migrations matches schema.rb and preserves profile visibility" do
    primary_pool = ActiveRecord::Base.connection_pool
    expected = schema_for(primary_pool)
    with_migration_pool do |pool|
      migrations = pool.migration_context
      migrations.migrate(20261001062104)
      pool.with_connection { |db| insert_legacy_profiles(db) }
      migrations.migrate

      actual = schema_for(pool)
      assert_equal expected.keys.sort, actual.keys.sort
      expected.each do |table, definition|
        assert_equal definition, actual.fetch(table), "Schema mismatch for #{table}"
      end

      pool.with_connection do |db|
        assert_equal [1, 0], db.select_values("SELECT visibility FROM developers_profiles ORDER BY user_id")

        # Reuse the loaded migration. Loading it again via MigrationContext can
        # discard its prior line counters when both directions run in one worker.
        ReplaceListedWithVisibilityOnDevelopersProfiles.new.migrate(:down)
        assert_equal [1, 0], db.select_values("SELECT listed FROM developers_profiles ORDER BY user_id")

        AddApprovedAtToHiringJobPosts.new.migrate(:down)
        assert_not db.column_exists?(:hiring_job_posts, :approved_at)
        assert db.column_exists?(:hiring_job_posts, :published_at)
      end
    end
    assert_same primary_pool, ActiveRecord::Base.connection_pool
  end

  private

  def insert_legacy_profiles(db)
    db.execute("INSERT INTO users (id, email) VALUES (1, 'listed@example.com'), (2, 'hidden@example.com')")
    db.execute(<<~SQL)
      INSERT INTO developers_profiles (user_id, handle, name, listed, created_at, updated_at)
      VALUES (1, 'listed', 'Listed', 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
             (2, 'hidden', 'Hidden', 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
    SQL
  end

  def with_migration_pool
    paths = ActiveRecord::Base.connection_pool.migrations_paths
    verbose = ActiveRecord::Migration.verbose
    ActiveRecord::Migration.verbose = false
    # The migrator asks ActiveRecord::Base for its connection, so give it
    # an isolated shard without replacing the primary test pool.
    ActiveRecord::Base.connected_to(role: :writing, shard: :migration_replay) do
      pool = ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:", migrations_paths: paths)
      assert_same pool, ActiveRecord::Base.connection_pool
      yield pool
    ensure
      ActiveRecord::Base.remove_connection
    end
  ensure
    ActiveRecord::Migration.verbose = verbose
  end

  def schema_for(pool)
    pool.with_connection do |db|
      db.tables.to_h do |table|
        columns = db.columns(table).map { |column| [column.name, column.sql_type, column.null, column.default] }.sort
        indexes = db.indexes(table).sort_by(&:name).map { |index| [index.name, index.columns, index.unique, index.where] }
        foreign_keys = db.foreign_keys(table).map { |key| [key.to_table, key.column, key.on_delete] }.sort
        [table, {columns:, indexes:, foreign_keys:}]
      end
    end
  end
end
