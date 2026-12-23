#!/usr/bin/env bash
# Test for the codebase claim in docs/deploy.md.
#
# firebase/firebase.json owns the list of function codebases. docs/deploy.md
# must point to that list and must never restate how many codebases it holds,
# because the number goes stale when a codebase joins the array.
#
# The real doc must pass check_doc. Each changed copy below restores one stale
# form and must fail check_doc, so the check cannot pass by matching nothing.
#
# Prints DEPLOY_DOC_CODEBASES_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/deploy_doc_codebases.test.sh   (run from the repo root)

set -u

DOC=docs/deploy.md
CONFIG=firebase/firebase.json
POINTER='`firebase.json` declares the codebases listed in its `functions` array'
OMIT='Omit it and you deploy'
COUNT='([0-9]+|two|three|four|five|six|seven|eight|nine|ten)'
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "DEPLOY_DOC_CODEBASES_TEST_FAILED: $1"
  exit 1
}

# Prints the reason and returns 1 if the doc at $1 restates a codebase count
# or lacks the pointer to the functions array.
check_doc() {
  local text
  text="$(tr -d '\r' < "$1")"
  if printf '%s\n' "$text" | grep -qiE "(^|[^a-z0-9])\**$COUNT\**[[:space:]]+(function[[:space:]]+)?codebases"; then
    echo "a count stands before the word codebases"
    return 1
  fi
  if printf '%s\n' "$text" | grep -iE 'omit (it|the codebase)' | grep -qiE "(^|[^a-z0-9])all[[:space:]]+\**$COUNT\**([^a-z0-9]|$)"; then
    echo "the omit sentence counts the codebases"
    return 1
  fi
  if ! printf '%s\n' "$text" | grep -qF "$POINTER"; then
    echo "the pointer to the functions array is missing"
    return 1
  fi
  return 0
}

# The config must hold the array the doc points to.
tr -d '\r' < "$CONFIG" | grep -qE '^[[:space:]]*"functions":[[:space:]]*\[' ||
  fail "$CONFIG has no functions array"
grep -qF "$OMIT" "$DOC" || fail "$DOC lost the omit sentence the changed copies edit"

# 1. The real doc.
reason="$(check_doc "$DOC")" || fail "real doc: $reason"

# Writes a copy of the doc with the fixed string $2 replaced by $3 to $1.
changed_copy() {
  awk -v from="$2" -v to="$3" '{
    i = index($0, from)
    if (i > 0) { $0 = substr($0, 1, i - 1) to substr($0, i + length(from)) }
    print
  }' "$DOC" > "$1"
  cmp -s "$DOC" "$1" && fail "changed copy $1 equals the real doc"
}

must_fail() {
  if check_doc "$1" > /dev/null; then
    fail "$2 passed the check"
  fi
}

# 2. A bold count word before "codebases".
changed_copy "$tmp/bold.md" "$POINTER" '`firebase.json` declares **three** codebases'
must_fail "$tmp/bold.md" "a bold count word"

# 3. A plain count word, with the pointer kept.
changed_copy "$tmp/plain.md" "$POINTER" "$POINTER, four codebases in all"
must_fail "$tmp/plain.md" "a plain count word"

# 4. A digit count, with the pointer kept.
changed_copy "$tmp/digit.md" "$POINTER" "$POINTER (4 function codebases)"
must_fail "$tmp/digit.md" "a digit count"

# 5. The omit sentence with a count.
changed_copy "$tmp/omit.md" "$OMIT" 'Omit it and you get all three.'
must_fail "$tmp/omit.md" "an omit sentence with a count"

# 6. The pointer removed, with no count added.
changed_copy "$tmp/nopointer.md" "$POINTER" '`firebase.json` declares the codebases'
must_fail "$tmp/nopointer.md" "a doc with no pointer"

echo "DEPLOY_DOC_CODEBASES_TEST_OK"
