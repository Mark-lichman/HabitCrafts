#!/usr/bin/env bash
# Drift check for the recorded standards counts (docs/standards.md,
# docs/plans/2026-12-23-standards-enforcement.md, PIN-2).
#
# Each standards check with live violations is a ratchet: its count is recorded
# in tool/standards_counts.txt and any change fails CI, so a count changes in
# the same commit as the code it measures. A check becomes zero-tolerance only
# at zero.
#
# Counts file format, one check per line:
#   <check> <count> <counter command>
# The counter command runs from the repo root through `bash -c`. It may print
# one site per line, and its last non-empty line must be the count. Lines that
# start with `#` and blank lines are skipped, so a `#` header can record the
# commit the counts were measured at.
#
# Prints STANDARDS_COUNTS_MATCH <check> <n> for each count that matches, then
# STANDARDS_COUNTS_OK, and exits 0 if every count matches.
# Prints STANDARDS_COUNTS_DRIFT <check> recorded=<n> actual=<m> for each count
# that differs, then exits 1.
# Exits 1 without STANDARDS_COUNTS_OK on any of these, so a broken file or
# counter never passes as a match:
#   STANDARDS_COUNTS_NO_FILE <file>          the counts file does not exist
#   STANDARDS_COUNTS_NONE <file>             it lists no check
#   STANDARDS_COUNTS_MISSING <check> ...     a line has no count or no command
#   STANDARDS_COUNTS_COUNTER_FAILED <check>  the counter exits nonzero, or its
#                                            last line is not a number, which
#                                            this line then quotes
# After each DRIFT or COUNTER_FAILED line it prints `  counter: <command>`,
# then each counter line before the last one, indented two spaces, so a CI
# log names the sites and the command that found them.
#
# Usage: bash tool/check_standards_counts.sh [counts file]   (run from the repo root)
# The optional argument names the counts file. It defaults to
# tool/standards_counts.txt, so a test can point it at a fixture.

set -u

COUNTS="${1:-tool/standards_counts.txt}"

if [ ! -f "$COUNTS" ]; then
  echo "STANDARDS_COUNTS_NO_FILE $COUNTS"
  exit 1
fi

# Read every line first, so no counter can read the counts file from stdin.
lines=()
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  case "$line" in
    '#'*) continue ;;
  esac
  [ -z "${line//[[:space:]]/}" ] && continue
  lines+=("$line")
done < "$COUNTS"

if [ "${#lines[@]}" -eq 0 ]; then
  echo "STANDARDS_COUNTS_NONE $COUNTS"
  exit 1
fi

# show_counter <command> <body>: prints the command, then every body line
# before the last one, each indented two spaces.
show_counter() {
  echo "  counter: $1"
  printf '%s\n' "$2" | sed '$d' | sed 's/^/  /'
}

failed=0
for line in "${lines[@]}"; do
  read -r check count cmd <<< "$line"

  if ! [[ "$count" =~ ^[0-9]+$ ]]; then
    echo "STANDARDS_COUNTS_MISSING $check no recorded count"
    failed=1
    continue
  fi
  if [ -z "$cmd" ]; then
    echo "STANDARDS_COUNTS_MISSING $check no counter command"
    failed=1
    continue
  fi

  raw="$(bash -c "$cmd" < /dev/null)"
  code=$?
  # The counter output without carriage returns or blank lines.
  body="$(printf '%s\n' "$raw" | tr -d '\r' | sed '/^[[:space:]]*$/d')"
  if [ "$code" -ne 0 ]; then
    echo "STANDARDS_COUNTS_COUNTER_FAILED $check exit=$code"
    show_counter "$cmd" "$body"
    failed=1
    continue
  fi

  last="$(printf '%s\n' "$body" | tail -n 1)"
  actual="${last//[[:space:]]/}"
  if ! [[ "$actual" =~ ^[0-9]+$ ]]; then
    echo "STANDARDS_COUNTS_COUNTER_FAILED $check last line is not a count: $last"
    show_counter "$cmd" "$body"
    failed=1
    continue
  fi

  # Compare as numbers, so a recorded 07 matches a counted 7.
  if [ "$((10#$actual))" -ne "$((10#$count))" ]; then
    echo "STANDARDS_COUNTS_DRIFT $check recorded=$count actual=$actual"
    show_counter "$cmd" "$body"
    failed=1
  else
    echo "STANDARDS_COUNTS_MATCH $check $count"
  fi
done

if [ "$failed" -ne 0 ]; then
  exit 1
fi
echo "STANDARDS_COUNTS_OK"
