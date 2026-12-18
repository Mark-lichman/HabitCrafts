#!/usr/bin/env bash
# Runs the tests for tool/migrate_practice_days.mjs, so the gate's *.test.sh loop finds them.
# The tests cover the pure goal transform and the argument parse. They never reach Firestore.
# Prints MIGRATE_PRACTICE_DAYS_TEST_OK and exits 0 if they pass.
# Usage: bash tool/migrate_practice_days.test.sh   (run from the repo root)

set -u

node --test tool/migrate_practice_days.test.mjs || {
  echo "MIGRATE_PRACTICE_DAYS_TEST_FAILED"
  exit 1
}
echo "MIGRATE_PRACTICE_DAYS_TEST_OK"
