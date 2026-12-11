require "test_helper"

class SchemaMigrationsTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "replaying the primary migrations produces the same schema as loading schema.rb" do
    primary_pool = ActiveRecord::Base.connection_pool
    expected = schema_for(primary_pool)
    actual = replay_schema(primary_pool.migrations_paths)

    assert_equal expected.keys.sort, actual.keys.sort
    expected.each do |table, definition|
      assert_equal definition, actual.fetch(table), "Schema mismatch for #{table}"
    end
    assert_same primary_pool, ActiveRecord::Base.connection_pool
  end

  private

  def replay_schema(paths)
    verbose = ActiveRecord::Migration.verbose
    ActiveRecord::Migration.verbose = false
    # The migrator asks ActiveRecord::Base for its connection, so give it
    # an isolated shard without replacing the primary test pool.
    ActiveRecord::Base.connected_to(role: :writing, shard: :migration_replay) do
      pool = ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:", migrations_paths: paths)
      assert_same pool, ActiveRecord::Base.connection_pool
      pool.migration_context.migrate
      schema_for(pool)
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
