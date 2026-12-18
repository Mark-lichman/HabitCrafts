#!/usr/bin/env bash
# Test that GLOSSARY.md states the first-run end rule the code uses (#476).
#
# Task 26 writes lesson_done at the last answerable try. Rule 4 of
# docs/learning-and-mastery-pathways.md says the same. GLOSSARY.md sits at the
# repo root, outside a lib, test and docs sweep, so this test guards it.
#
# 1. GLOSSARY.md must not say "last try" anywhere.
# 2. The First run row must say "the last answerable try is answered".
#
# Prints GLOSSARY_FIRST_RUN_TEST_OK and exits 0 if both hold.
# Usage: bash tool/glossary_first_run.test.sh   (run from the repo root)

set -u

GLOSSARY=GLOSSARY.md

fail() {
  echo "GLOSSARY_FIRST_RUN_TEST_FAILED: $1"
  exit 1
}

[ -f "$GLOSSARY" ] || fail "$GLOSSARY not found"

# 1. No "last try" claim survives.
if grep -n 'last try' "$GLOSSARY"; then
  fail "$GLOSSARY still says \"last try\""
fi

# 2. The First run row states the last answerable try.
grep -E '^\| First run \|' "$GLOSSARY" | grep -q 'the last answerable try is answered' \
  || fail "First run row does not say \"the last answerable try is answered\""

echo GLOSSARY_FIRST_RUN_TEST_OK
