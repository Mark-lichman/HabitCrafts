#!/usr/bin/env bash
# Counts test references to the live Firebase project (docs/standards.md S10;
# docs/plans/2026-12-23-standards-enforcement.md, Task 5).
#
# A hit is a line that names the live project id under test/, under firebase/rules-tests/
# (node_modules skipped), or in a tool/*.test.* file. Two lines are not hits: the refusal
# constants in test/flutter_test_config.dart and firebase/rules-tests/_project_guard.js,
# which name the id only to refuse it. Operator scripts, such as firebase/functions/package.json,
# are not tests and are not searched.
#
# Prints each hit as <path>:<line>:<text>, then the count on the last line, as
# tool/check_standards_counts.sh expects. Exits 0 whatever the count.
#
# Usage: bash tool/standards/prod_refs.sh [repo root]   (the root defaults to .)

set -u

ROOT="${1:-.}"
cd "$ROOT" || exit 2

# Built in two parts, so this script holds no hit of its own.
ID="tiny-habits-""jf61nl"

# The two refusal lines, as <path>:<line>:<text>. A comment that names the id is still a hit.
REFUSALS="^(test/flutter_test_config\.dart:[0-9]+:const productionFirebaseProjectId = '$ID';|firebase/rules-tests/_project_guard\.js:[0-9]+:const PRODUCTION_PROJECT_ID = '$ID';)[[:space:]]*$"

paths=()
[ -d test ] && paths+=(test)
[ -d firebase/rules-tests ] && paths+=(firebase/rules-tests)
for f in tool/*.test.*; do
  [ -f "$f" ] && paths+=("$f")
done

hits=""
if [ "${#paths[@]}" -gt 0 ]; then
  hits="$(grep -rnF --exclude-dir=node_modules "$ID" "${paths[@]}" | tr -d '\r' | grep -vE "$REFUSALS" | sort)"
fi

if [ -n "$hits" ]; then
  printf '%s\n' "$hits"
  printf '%s\n' "$hits" | wc -l | tr -d ' '
else
  echo 0
fi
