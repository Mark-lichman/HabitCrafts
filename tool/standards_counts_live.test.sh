#!/usr/bin/env bash
# Live drift test for the recorded standards counts (docs/standards.md).
#
# tool/check_standards_counts.test.sh proves the script on fixtures only.
# This test runs the script on the real tool/standards_counts.txt, as the
# standards-checks job of .github/workflows/ci.yml does, so a count that
# drifts turns the local WAR gate red too, not only CI.
#
# Prints STANDARDS_COUNTS_LIVE_TEST_OK and exits 0 if the script exits 0 and
# prints STANDARDS_COUNTS_OK. Otherwise it echoes the script output, prints
# STANDARDS_COUNTS_LIVE_TEST_FAILED and exits 1.
# Usage: bash tool/standards_counts_live.test.sh   (run from the repo root)

set -u

out="$(bash tool/check_standards_counts.sh 2>&1)"
code=$?

if [ "$code" -ne 0 ] || ! printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_OK'; then
  printf '%s\n' "$out"
  echo "STANDARDS_COUNTS_LIVE_TEST_FAILED: tool/check_standards_counts.sh exit=$code"
  exit 1
fi

echo "STANDARDS_COUNTS_LIVE_TEST_OK"
