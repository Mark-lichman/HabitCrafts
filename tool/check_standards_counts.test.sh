#!/usr/bin/env bash
# Test for tool/check_standards_counts.sh
# (docs/plans/2026-12-23-standards-enforcement.md, Task 1, PIN-2).
#
# Feeds the script fixture counts files whose one counter is a fake script
# under a temp folder, so the test needs no real counter and no
# tool/standards_counts.txt.
#
# 1. A matching count prints STANDARDS_COUNTS_OK and exits 0, also with CRLF
#    lines in the counts file or in the counter output.
# 2. A changed count prints STANDARDS_COUNTS_DRIFT for that check and exits 1.
#    The drift output names the counter command and each site line.
# 3. A counter that exits nonzero exits 1, even after it prints a valid count,
#    and so does one whose last line is not a number. That failure quotes the line.
# 4. A line with no count exits 1, and so does a counts file that is missing
#    or lists no check.
#
# Prints CHECK_STANDARDS_COUNTS_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/check_standards_counts.test.sh   (run from the repo root)

set -u

SCRIPT=tool/check_standards_counts.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "CHECK_STANDARDS_COUNTS_TEST_FAILED: $1"
  exit 1
}

# The fake counter prints two sites, then the count 2, as the real counters do.
printf '%s\n' '#!/usr/bin/env bash' 'echo "lib/a.dart:3"' 'echo "lib/b.dart:9"' 'echo 2' > "$tmp/fake_counter.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "counter broke" >&2' 'exit 3' > "$tmp/broken_counter.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "lib/d.dart:1"' 'echo "no number here"' > "$tmp/wordy_counter.sh"
# Prints CRLF lines with a blank line and a spaces-only line after the count.
printf '%s\n' '#!/usr/bin/env bash' "printf 'lib/e.dart:2\\r\\n\\r\\n1\\r\\n   \\r\\n'" > "$tmp/crlf_counter.sh"
# Prints a valid count, then exits 3, so only the exit-code guard can catch it.
printf '%s\n' '#!/usr/bin/env bash' 'echo "lib/c.dart:4"' 'echo 1' 'exit 3' > "$tmp/late_fail_counter.sh"

# run <counts file>: sets $out and $code.
run() {
  out="$(bash "$SCRIPT" "$1" 2>&1)"
  code=$?
  printf '%s\n' "$out"
}

# 1. Matching count. The header and blank line must be skipped.
printf '%s\n' '# measured at deadbeef' '' "fake_check 2 bash $tmp/fake_counter.sh" > "$tmp/match.txt"
run "$tmp/match.txt"
[ "$code" -eq 0 ] || fail "matching count exited $code, expected 0"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_OK' || fail "matching count did not print STANDARDS_COUNTS_OK"

# 1b. CRLF line endings, as a Windows checkout may write them, still match.
printf '%s\r\n' "fake_check 2 bash $tmp/fake_counter.sh" > "$tmp/crlf.txt"
run "$tmp/crlf.txt"
[ "$code" -eq 0 ] || fail "CRLF counts file exited $code, expected 0"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_OK' || fail "CRLF counts file did not print STANDARDS_COUNTS_OK"

# 1c. CRLF counter output with blank lines after the count still matches, and
#     a drift on it prints the site with no carriage return.
printf '%s\n' "crlf_check 1 bash $tmp/crlf_counter.sh" > "$tmp/crlfout.txt"
run "$tmp/crlfout.txt"
[ "$code" -eq 0 ] || fail "CRLF counter output exited $code, expected 0"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_OK' || fail "CRLF counter output did not print STANDARDS_COUNTS_OK"
printf '%s\n' "crlf_check 4 bash $tmp/crlf_counter.sh" > "$tmp/crlfdrift.txt"
run "$tmp/crlfdrift.txt"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_DRIFT crlf_check recorded=4 actual=1' ||
  fail "CRLF counter drift did not print the crlf_check drift line"
printf '%s\n' "$out" | grep -qx '  lib/e.dart:2' || fail "CRLF counter drift did not print site lib/e.dart:2"
[[ "$out" == *$'\r'* ]] && fail "CRLF counter drift printed a carriage return"

# 2. Changed count.
printf '%s\n' "fake_check 5 bash $tmp/fake_counter.sh" > "$tmp/drift.txt"
run "$tmp/drift.txt"
[ "$code" -eq 1 ] || fail "changed count exited $code, expected 1"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_DRIFT fake_check recorded=5 actual=2' ||
  fail "changed count did not print the fake_check drift line"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_OK' && fail "changed count printed STANDARDS_COUNTS_OK"
printf '%s\n' "$out" | grep -qxF "  counter: bash $tmp/fake_counter.sh" ||
  fail "changed count did not print the counter command"
printf '%s\n' "$out" | grep -qx '  lib/a.dart:3' || fail "changed count did not print site lib/a.dart:3"
printf '%s\n' "$out" | grep -qx '  lib/b.dart:9' || fail "changed count did not print site lib/b.dart:9"
printf '%s\n' "$out" | grep -qx '  2' && fail "changed count printed the count line as a site"

# 2b. One drifted check among matching ones still fails, and names only the drift.
printf '%s\n' "good_check 2 bash $tmp/fake_counter.sh" "bad_check 1 bash $tmp/fake_counter.sh" > "$tmp/mixed.txt"
run "$tmp/mixed.txt"
[ "$code" -eq 1 ] || fail "mixed file exited $code, expected 1"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_DRIFT bad_check recorded=1 actual=2' ||
  fail "mixed file did not print the bad_check drift line"
printf '%s\n' "$out" | grep -q 'STANDARDS_COUNTS_DRIFT good_check' && fail "mixed file reported drift on good_check"

# 3. A counter that fails to run.
printf '%s\n' "broken_check 0 bash $tmp/broken_counter.sh" > "$tmp/broken.txt"
run "$tmp/broken.txt"
[ "$code" -eq 1 ] || fail "failing counter exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_COUNTER_FAILED broken_check' ||
  fail "failing counter did not print STANDARDS_COUNTS_COUNTER_FAILED"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_OK' && fail "failing counter printed STANDARDS_COUNTS_OK"

# 3b. A counter that exits 0 but prints no count.
printf '%s\n' "wordy_check 0 bash $tmp/wordy_counter.sh" > "$tmp/wordy.txt"
run "$tmp/wordy.txt"
[ "$code" -eq 1 ] || fail "count-free counter exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_COUNTER_FAILED wordy_check' ||
  fail "count-free counter did not print STANDARDS_COUNTS_COUNTER_FAILED"
printf '%s\n' "$out" | grep -qxF "  counter: bash $tmp/wordy_counter.sh" ||
  fail "count-free counter did not print the counter command"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_COUNTER_FAILED wordy_check last line is not a count: no number here' ||
  fail "count-free counter did not quote its last line"
printf '%s\n' "$out" | grep -qx '  lib/d.dart:1' || fail "count-free counter did not print site lib/d.dart:1"

# 3c. A counter that prints a valid count, then exits nonzero.
printf '%s\n' "late_check 1 bash $tmp/late_fail_counter.sh" > "$tmp/late.txt"
run "$tmp/late.txt"
[ "$code" -eq 1 ] || fail "late-failing counter exited $code, expected 1"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_COUNTER_FAILED late_check exit=3' ||
  fail "late-failing counter did not print COUNTER_FAILED with exit=3"
printf '%s\n' "$out" | grep -qx '  lib/c.dart:4' || fail "late-failing counter did not print site lib/c.dart:4"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_OK' && fail "late-failing counter printed STANDARDS_COUNTS_OK"

# 3d. A counter command that does not exist.
printf '%s\n' "ghost_check 0 bash $tmp/no_such_counter.sh" > "$tmp/ghost.txt"
run "$tmp/ghost.txt"
[ "$code" -eq 1 ] || fail "missing counter exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_COUNTER_FAILED ghost_check' ||
  fail "missing counter did not print STANDARDS_COUNTS_COUNTER_FAILED"

# 4. A line with no recorded count.
printf '%s\n' "fake_check bash $tmp/fake_counter.sh" > "$tmp/nocount.txt"
run "$tmp/nocount.txt"
[ "$code" -eq 1 ] || fail "count-free line exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_MISSING fake_check' ||
  fail "count-free line did not print STANDARDS_COUNTS_MISSING"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_MISSING fake_check no recorded count' ||
  fail "count-free line did not say no recorded count"

# 4b. A count with no counter command.
printf '%s\n' "fake_check 2" > "$tmp/nocommand.txt"
run "$tmp/nocommand.txt"
[ "$code" -eq 1 ] || fail "command-free line exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_MISSING fake_check' ||
  fail "command-free line did not print STANDARDS_COUNTS_MISSING"
printf '%s\n' "$out" | grep -qx 'STANDARDS_COUNTS_MISSING fake_check no counter command' ||
  fail "command-free line did not say no counter command"

# 4c. A counts file with only comments.
printf '%s\n' '# measured at deadbeef' > "$tmp/empty.txt"
run "$tmp/empty.txt"
[ "$code" -eq 1 ] || fail "check-free file exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_NONE' || fail "check-free file did not print STANDARDS_COUNTS_NONE"

# 4d. No counts file at all.
run "$tmp/absent.txt"
[ "$code" -eq 1 ] || fail "absent file exited $code, expected 1"
printf '%s\n' "$out" | grep -q '^STANDARDS_COUNTS_NO_FILE' || fail "absent file did not print STANDARDS_COUNTS_NO_FILE"

echo "CHECK_STANDARDS_COUNTS_TEST_OK"
