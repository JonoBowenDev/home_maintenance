#!/usr/bin/env bash
# Builds a throwaway database from the migrations and runs the privacy tests.
# Uses the usual PGHOST, PGUSER and PGPASSWORD. GitHub runs this on every pull
# request; it never touches the real Supabase project.
set -euo pipefail
cd "$(dirname "$0")/.."
db=home_maintenance_privacy_test
psql -qX -d postgres -c "drop database if exists $db" -c "create database $db"
trap 'psql -qX -d postgres -c "drop database if exists $db" \
  -c "drop role if exists anon, authenticated, service_role"' EXIT
export PGOPTIONS="-c client_min_messages=warning"
run() { psql -qXAt -v ON_ERROR_STOP=1 -d "$db" "$@"; }
run -f tests/supabase_stub.sql
for file in migrations/*.sql; do run -1 -f "$file"; done
# Migrations say "safe to run again", so the newest one is run twice.
newest=$(ls migrations/*.sql | tail -1)
run -1 -f "$newest"
run -f tests/privacy_test.sql
