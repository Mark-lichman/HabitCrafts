#!/usr/bin/env bash
# Drift check for the recorded lint warning counts (docs/standards.md S1).
#
# The seam lint file, lib/custom_code/analysis_options.yaml, records the live
# warning count of each ratchet and style rule as a trailing `# count: <n>`
# comment on its rule line. A count in a comment goes stale the moment code
# changes, so this script compares every recorded count with the analyzer.
#
# It runs the analyzer over every fenced folder (lib/custom_code, each
# lib/components/pages/quiet_room_* folder, lib/components/pages/devices_page
# and lib/quiet_room), counts the `warning` lines per rule, and compares each
# count with the recorded one.
#
# Prints LINT_COUNTS_OK and exits 0 if every recorded count matches.
# Prints LINT_COUNTS_DRIFT <rule> recorded=<n> actual=<m> for each rule whose
# count differs, then exits 1.
# Prints LINT_COUNTS_NONE and exits 1 if the seam file records no count, and
# LINT_COUNTS_ANALYZE_FAILED and exits 1 if the analyzer printed no summary,
# so a broken run never passes as a match.
#
# Usage: bash tool/check_lint_counts.sh [seam file]   (run from the repo root)
# The optional argument names the file to read the recorded counts from. It
# defaults to lib/custom_code/analysis_options.yaml. The analyzer still uses the
# real seam file, so a test can point the argument at a changed copy.
# FLUTTER overrides the flutter binary. It defaults to /c/src/flutter/bin/flutter
# when that exists, else `flutter` on PATH (CI).

set -u

SEAM="${1:-lib/custom_code/analysis_options.yaml}"

if [ ! -f "$SEAM" ]; then
  echo "LINT_COUNTS_NO_SEAM_FILE $SEAM"
  exit 1
fi

if [ -z "${FLUTTER:-}" ]; then
  if [ -x /c/src/flutter/bin/flutter ]; then
    FLUTTER=/c/src/flutter/bin/flutter
  else
    FLUTTER=flutter
  fi
fi

# Recorded counts, one "<rule> <n>" pair per line, from rule lines such as
#   avoid_print: warning # count: 10
# A prose comment line starts with `#`, so it never matches.
recorded="$(tr -d '\r' < "$SEAM" |
  sed -nE 's/^[[:space:]]+([a-z_]+):[[:space:]]*[a-z]+[[:space:]]*#[[:space:]]*count:[[:space:]]*([0-9]+)[[:space:]]*$/\1 \2/p')"

if [ -z "$recorded" ]; then
  echo "LINT_COUNTS_NONE $SEAM"
  exit 1
fi

# The fenced folders: the seam itself and every folder that includes it.
folders=(lib/custom_code)
for d in lib/components/pages/quiet_room_* lib/components/pages/devices_page lib/quiet_room; do
  [ -d "$d" ] && folders+=("$d")
done

out="$("$FLUTTER" analyze --no-fatal-infos --no-fatal-warnings "${folders[@]}" 2>&1 | tr -d '\r')"

if ! printf '%s\n' "$out" | grep -qE '(issues? found|No issues found)'; then
  printf '%s\n' "$out" | tail -n 20
  echo "LINT_COUNTS_ANALYZE_FAILED"
  exit 1
fi

# Warning lines end with the rule name after the last separator. Windows
# prints ' - ' between fields. Linux prints a bullet ' • '.
warning_rules="$(printf '%s\n' "$out" |
  grep -E '^[[:space:]]*warning (-|•) ' |
  sed -E 's/^.* (-|•) ([a-z_]+)[[:space:]]*$/\2/')"

drift=0
while read -r rule count; do
  [ -z "$rule" ] && continue
  actual="$(printf '%s\n' "$warning_rules" | grep -cxF "$rule")"
  if [ "$actual" != "$count" ]; then
    echo "LINT_COUNTS_DRIFT $rule recorded=$count actual=$actual"
    drift=1
  else
    echo "LINT_COUNT_MATCH $rule $count"
  fi
done <<< "$recorded"

if [ "$drift" -ne 0 ]; then
  exit 1
fi
echo "LINT_COUNTS_OK"
