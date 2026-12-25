#!/usr/bin/env bash
# Test that docs/deploy.md names every usage field the sheet functions write
# (plan 2026-12-19-navigation-and-journeys, phase 1 sweep).
#
# The functions in firebase/sheet_functions write the usage count with
# `tx.set(usageRef, { <field>: ... })`. The deploy doc lists the fields of
# users/{uid}/jp_usage/{yyyy-mm} in one bracketed line. That list must equal
# the set of fields the code writes, so a new field cannot go unnamed.
#
# The real doc must pass. Each changed copy below drops or adds one field and
# must fail, so the check cannot pass by matching nothing.
#
# Prints USAGE_FIELDS_DOC_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/usage_fields_doc.test.sh   (run from the repo root)

set -u

DEPLOY=docs/deploy.md
SRC=firebase/sheet_functions
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "USAGE_FIELDS_DOC_TEST_FAILED: $1"
  exit 1
}

[ -f "$DEPLOY" ] || fail "$DEPLOY not found"
[ -d "$SRC" ] || fail "$SRC not found"

# The sorted fields the code writes to the usage document.
code_fields() {
  find "$SRC" -maxdepth 1 -name '*.js' ! -name '*.test.js' -print0 |
    xargs -0 cat | tr -d '\r' |
    sed -nE 's/.*tx\.set\(usageRef, \{ *([A-Za-z]+):.*/\1/p' | sort -u
}

# The sorted fields the doc at $1 lists in the line after the jp_usage path.
doc_fields() {
  tr -d '\r' < "$1" |
    grep -A1 -F '`users/{uid}/jp_usage/{yyyy-mm}`' |
    grep -E '^\(`' | head -n1 |
    sed -E 's/^\(([^)]*)\).*/\1/' | tr ',' '\n' |
    sed -E 's/[` ]//g' | grep -v '^$' | sort -u
}

check_doc() {
  local want got
  want="$(code_fields)"
  got="$(doc_fields "$1")"
  [ -n "$got" ] || { echo "$1 lists no usage fields"; return 1; }
  [ "$want" = "$got" ] || {
    echo "$1 lists [$(echo $got)] but the code writes [$(echo $want)]"
    return 1
  }
}

[ -n "$(code_fields)" ] || fail "$SRC writes no usage field"
echo "$(code_fields)" | grep -qx countChecks || fail "$SRC writes no countChecks"

check_doc "$DEPLOY" || fail "the real doc"

# Mutation: a doc that drops countChecks must fail.
sed -e 's/`countChecks`, //' "$DEPLOY" > "$tmp/drop.md"
cmp -s "$DEPLOY" "$tmp/drop.md" && fail "the drop mutation changed nothing"
check_doc "$tmp/drop.md" >/dev/null && fail "a doc without countChecks passed"

# Mutation: a doc that names a field the code never writes must fail.
sed -e 's/`crops`)/`crops`, `pages`)/' "$DEPLOY" > "$tmp/extra.md"
cmp -s "$DEPLOY" "$tmp/extra.md" && fail "the extra mutation changed nothing"
check_doc "$tmp/extra.md" >/dev/null && fail "a doc with an unwritten field passed"

echo USAGE_FIELDS_DOC_TEST_OK
