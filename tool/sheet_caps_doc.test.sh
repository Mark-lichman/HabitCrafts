#!/usr/bin/env bash
# Test for the sheet cap claims in docs/deploy.md and the course upload runbook
# (plan 2026-12-16-sheet-upload-and-extraction, Task 8).
#
# firebase/sheet_functions/config.js owns the page cap and the monthly
# extraction cap. Both docs must point to that file and must never restate a
# cap value, because a restated value goes stale when the config changes.
# docs/deploy.md must also deploy the sheet_functions codebase by name and
# diff storage.rules against the console before the rules deploy.
#
# The real docs must pass check_doc. Each changed copy below adds one stale
# form and must fail check_doc, so the check cannot pass by matching nothing.
#
# Prints SHEET_CAPS_DOC_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/sheet_caps_doc.test.sh   (run from the repo root)

set -u

CONFIG=firebase/sheet_functions/config.js
DEPLOY=docs/deploy.md
RUNBOOK=docs/runbooks/course-material-upload.md
POINTER='firebase/sheet_functions/config.js'
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "SHEET_CAPS_DOC_TEST_FAILED: $1"
  exit 1
}

for f in "$CONFIG" "$DEPLOY" "$RUNBOOK"; do
  [ -f "$f" ] || fail "$f not found"
done

# The integer value of a `NAME: <digits>,` line in the config.
config_value() {
  tr -d '\r' < "$CONFIG" | sed -nE "s/^[[:space:]]*$1:[[:space:]]*([0-9]+),.*/\1/p"
}

PAGE_CAP="$(config_value PAGE_CAP)"
MONTH_CAP="$(config_value MONTHLY_EXTRACTION_CAP)"
[ -n "$PAGE_CAP" ] || fail "$CONFIG sets no PAGE_CAP"
[ -n "$MONTH_CAP" ] || fail "$CONFIG sets no MONTHLY_EXTRACTION_CAP"

# The number words this test knows, so "four pages" counts like "4 pages".
number_word() {
  case "$1" in
    1) echo one ;; 2) echo two ;; 3) echo three ;; 4) echo four ;;
    5) echo five ;; 6) echo six ;; 7) echo seven ;; 8) echo eight ;;
    9) echo nine ;; 10) echo ten ;; 12) echo twelve ;; 15) echo fifteen ;;
    20) echo twenty ;; 25) echo twenty-five ;; 30) echo thirty ;;
    50) echo fifty ;; 100) echo hundred ;;
    *) echo "" ;;
  esac
}

# Prints the reason and returns 1 if the doc at $1 restates the cap value $2
# next to a word in the regex $3, or next to "cap" or "limit".
restates() {
  local doc="$1" value="$2" nouns="$3" word forms text
  word="$(number_word "$value")"
  forms="$value"
  [ -n "$word" ] && forms="$value|$word"
  text="$(tr -d '\r' < "$doc")"
  if printf '%s\n' "$text" |
    grep -qiE "(^|[^0-9a-z.,])\**($forms)\**[[:space:]]+([a-z]+[[:space:]]+)?($nouns)([^a-z]|$)"; then
    echo "a count of $value stands before ($nouns)"
    return 1
  fi
  if printf '%s\n' "$text" |
    grep -qiE "(cap|limit)[^.;:]{0,40}([^0-9a-z.,_]|^)\**($forms)\**([^0-9a-z.,_]|$)"; then
    echo "a cap or limit sentence states $value"
    return 1
  fi
  return 0
}

# Prints the reason and returns 1 if the doc at $1 restates a cap value or
# lacks the pointer to the config.
check_doc() {
  local reason
  reason="$(restates "$1" "$PAGE_CAP" 'pages?|page files?')" || { echo "$reason"; return 1; }
  reason="$(restates "$1" "$MONTH_CAP" 'extractions?|sheets?|uploads?')" || { echo "$reason"; return 1; }
  if ! tr -d '\r' < "$1" | grep -qF "$POINTER"; then
    echo "the pointer to $POINTER is missing"
    return 1
  fi
  return 0
}

# Prints the reason and returns 1 if the deploy doc at $1 lacks the
# sheet_functions deploy or the storage rules console diff.
check_deploy() {
  local text
  text="$(tr -d '\r' < "$1")"
  printf '%s\n' "$text" | grep -qE 'firebase deploy --only functions:sheet_functions[[:space:]]+--project tiny-habits-jf61nl' ||
    { echo "no sheet_functions deploy command"; return 1; }
  printf '%s\n' "$text" | grep -qE 'functions:secrets:set OPENROUTER_API_KEY' ||
    { echo "no provider key secret step"; return 1; }
  printf '%s\n' "$text" | grep -qiE 'diff `?storage\.rules`? (with|against) the (live|console)' ||
    { echo "no storage rules console diff"; return 1; }
  return 0
}

# 1. The real docs.
reason="$(check_doc "$DEPLOY")" || fail "$DEPLOY: $reason"
reason="$(check_doc "$RUNBOOK")" || fail "$RUNBOOK: $reason"
reason="$(check_deploy "$DEPLOY")" || fail "$DEPLOY: $reason"

# Writes a copy of the doc $2 with the line $3 appended to $1.
appended_copy() {
  { cat "$2"; printf '\n%s\n' "$3"; } > "$1"
}

must_fail() {
  if check_doc "$1" > /dev/null; then
    fail "$2 passed the check"
  fi
}

# 2. A digit page count.
appended_copy "$tmp/pages.md" "$RUNBOOK" "The function reads at most $PAGE_CAP pages."
must_fail "$tmp/pages.md" "a digit page count"

# 3. A page count spelled out, if this test knows the word.
word="$(number_word "$PAGE_CAP")"
if [ -n "$word" ]; then
  appended_copy "$tmp/pageword.md" "$RUNBOOK" "The function reads the first **$word** pages."
  must_fail "$tmp/pageword.md" "a page count in words"
fi

# 4. The monthly cap with its noun.
appended_copy "$tmp/month.md" "$DEPLOY" "Each account gets $MONTH_CAP extractions a month."
must_fail "$tmp/month.md" "a monthly extraction count"

# 5. The monthly cap in a cap sentence.
appended_copy "$tmp/capline.md" "$DEPLOY" "The monthly cap is $MONTH_CAP per account."
must_fail "$tmp/capline.md" "a cap sentence with the value"

# 6. A doc with no pointer to the config.
grep -vF "$POINTER" "$RUNBOOK" > "$tmp/nopointer.md"
must_fail "$tmp/nopointer.md" "a doc with no pointer"

# 7. A deploy doc with no sheet_functions deploy.
grep -vE 'functions:sheet_functions' "$DEPLOY" > "$tmp/nodeploy.md"
if check_deploy "$tmp/nodeploy.md" > /dev/null; then
  fail "a deploy doc with no sheet_functions deploy passed the check"
fi

# 8. A deploy doc with no storage rules diff.
grep -viE 'diff `?storage\.rules`? (with|against) the (live|console)' "$DEPLOY" > "$tmp/nodiff.md"
if check_deploy "$tmp/nodiff.md" > /dev/null; then
  fail "a deploy doc with no storage rules diff passed the check"
fi

echo "SHEET_CAPS_DOC_TEST_OK"
