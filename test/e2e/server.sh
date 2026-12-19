#!/bin/sh
set -eu

database_dir=$(mktemp -d "tmp/playwright-db.XXXXXX")
trap 'rm -rf -- "$database_dir"' EXIT
trap 'exit 0' INT TERM

export RAILS_ENV=test COVERAGE=0
export SLACK_INVITE_URL=https://example.com/slack-invite
export DATABASE_URL="sqlite3:$database_dir/primary.sqlite3"
export PRIMARY_DATABASE_URL="$DATABASE_URL"
for name in QUEUE CACHE CABLE ERRORS RAILS_PULSE; do
  export "${name}_DATABASE_URL=sqlite3:$database_dir/${name}.sqlite3"
done

bin/rails db:prepare
bin/rails runner test/e2e/seed.rb
bin/rails server --binding 127.0.0.1 --port 3100 --pid "$database_dir/server.pid"
