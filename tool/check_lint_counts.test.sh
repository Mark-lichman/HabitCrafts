#!/usr/bin/env bash
# Test for tool/check_lint_counts.sh (End state 11, PIN-13).
#
# 1. The real seam file must print LINT_COUNTS_OK and exit 0.
# 2. A copy with one count raised by one must print LINT_COUNTS_DRIFT for that
#    rule and exit 1.
# 3. A copy with no `# count:` comment must print LINT_COUNTS_NONE and exit 1,
#    so a file that records nothing never passes as a match.
#
# Prints CHECK_LINT_COUNTS_TEST_OK and exits 0 if all three hold.
# Usage: bash tool/check_lint_counts.test.sh   (run from the repo root)

set -u

SCRIPT=tool/check_lint_counts.sh
SEAM=lib/custom_code/analysis_options.yaml
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "CHECK_LINT_COUNTS_TEST_FAILED: $1"
  exit 1
}

# 1. Unchanged seam file.
out="$(bash "$SCRIPT")"
code=$?
printf '%s\n' "$out"
[ "$code" -eq 0 ] || fail "real seam file exited $code"
printf '%s\n' "$out" | grep -qx 'LINT_COUNTS_OK' || fail "real seam file did not print LINT_COUNTS_OK"

# 2. One count raised by one.
recorded="$(tr -d '\r' < "$SEAM" | sed -nE 's/^[[:space:]]+avoid_print:.*#[[:space:]]*count:[[:space:]]*([0-9]+)[[:space:]]*$/\1/p')"
[ -n "$recorded" ] || fail "seam file records no avoid_print count"
changed=$((recorded + 1))
tr -d '\r' < "$SEAM" |
  sed -E "s/^([[:space:]]+avoid_print:.*#[[:space:]]*count:[[:space:]]*)[0-9]+/\1$changed/" > "$tmp/changed.yaml"
grep -q "avoid_print: warning # count: $changed" "$tmp/changed.yaml" || fail "could not write the changed copy"

out="$(bash "$SCRIPT" "$tmp/changed.yaml")"
code=$?
printf '%s\n' "$out"
[ "$code" -eq 1 ] || fail "changed copy exited $code, expected 1"
printf '%s\n' "$out" | grep -qx "LINT_COUNTS_DRIFT avoid_print recorded=$changed actual=$recorded" ||
  fail "changed copy did not print the avoid_print drift line"
printf '%s\n' "$out" | grep -qx 'LINT_COUNTS_OK' && fail "changed copy printed LINT_COUNTS_OK"

# 3. No recorded count at all.
tr -d '\r' < "$SEAM" | sed -E 's/[[:space:]]*#[[:space:]]*count:[[:space:]]*[0-9]+//' > "$tmp/none.yaml"
out="$(bash "$SCRIPT" "$tmp/none.yaml")"
code=$?
printf '%s\n' "$out"
[ "$code" -eq 1 ] || fail "count-free copy exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^LINT_COUNTS_NONE ' || fail "count-free copy did not print LINT_COUNTS_NONE"

echo "CHECK_LINT_COUNTS_TEST_OK"
