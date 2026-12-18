#!/usr/bin/env bash
# Test that the phone-by-hand steps name the home card the tester starts.
#
# Section 6 of docs/testing/learning-mastery-test-plan.md runs on a phone.
# Home shows daily practice and one lesson card. Step 2 opens a new word with
# a teach card, which is the daily practice. "Start the lesson" could send the
# tester to the lesson card, so step 2 must name the daily practice.
#
# 1. Section 6 step 2 must say "Start the daily practice."
# 2. Section 6 must not say "Start the lesson." anywhere.
#
# Prints PHONE_TEST_PLAN_START_TEST_OK and exits 0 if both hold.
# Usage: bash tool/phone_test_plan_start.test.sh   (run from the repo root)

set -u

PLAN=docs/testing/learning-mastery-test-plan.md

fail() {
  echo "PHONE_TEST_PLAN_START_TEST_FAILED: $1"
  exit 1
}

[ -f "$PLAN" ] || fail "$PLAN not found"

# Section 6 runs from its heading to the next "## " heading.
SECTION=$(awk '/^## 6\. /{on=1; print; next} on && /^## /{exit} on{print}' "$PLAN")
[ -n "$SECTION" ] || fail "section 6 not found in $PLAN"

# 1. Step 2 names the daily practice.
printf '%s\n' "$SECTION" | grep -q '^2\. Start the daily practice\. ' \
  || fail "section 6 step 2 does not say \"Start the daily practice.\""

# 2. No step says "Start the lesson."
if printf '%s\n' "$SECTION" | grep -n 'Start the lesson\.'; then
  fail "section 6 still says \"Start the lesson.\""
fi

echo PHONE_TEST_PLAN_START_TEST_OK
