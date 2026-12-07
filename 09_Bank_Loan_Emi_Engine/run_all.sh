#!/usr/bin/env bash
# Build the whole Bank Loan & EMI Engine in a PostgreSQL database.
# Usage: ./run_all.sh [database]   (uses standard PG* env vars for host/user)
set -euo pipefail
DB="${1:-bankloan}"
cd "$(dirname "$0")"
for f in sql/01_schema.sql sql/02_core_functions.sql sql/03_seed_data.sql \
         sql/04_allocation_engine.sql sql/05_snapshot_engine.sql sql/06_collections_and_views.sql; do
  echo ">> $f"
  psql -d "$DB" -v ON_ERROR_STOP=1 -q -f "$f"
done
echo ">> tests"
psql -d "$DB" -v ON_ERROR_STOP=1 -q -f tests/test_integrity.sql
echo "Done. Try: psql -d $DB -f analytics/03_asset_quality_gnpa.sql"
