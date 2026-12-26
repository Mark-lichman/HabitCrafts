#!/usr/bin/env bash
# Test for tool/standards/prod_refs.sh
# (docs/plans/2026-12-23-standards-enforcement.md, Task 5).
#
# Builds a fixture repo in a temp folder and runs the counter on it:
# 1. Hits under test/, firebase/rules-tests/ and tool/*.test.* count, one line each.
# 2. The two refusal lines do not count, but a comment that names the id in the same file does.
# 3. node_modules, operator scripts and files outside the three places do not count.
# 4. A tree with no hit prints 0.
#
# Prints PROD_REFS_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/standards/prod_refs.test.sh   (run from the repo root)

set -u

SCRIPT="$(pwd)/tool/standards/prod_refs.sh"
ID="tiny-habits-""jf61nl"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "PROD_REFS_TEST_FAILED: $1"
  printf '%s\n' "$out"
  exit 1
}

root="$tmp/repo"
mkdir -p "$root/test/sub" "$root/firebase/rules-tests/node_modules/x" "$root/firebase/functions" \
  "$root/tool/standards" "$root/lib"

# The two refusal lines, which must not count.
printf '%s\n' "const productionFirebaseProjectId = '$ID';" > "$root/test/flutter_test_config.dart"
printf '%s\r\n' "const PRODUCTION_PROJECT_ID = '$ID';" > "$root/firebase/rules-tests/_project_guard.js"
# A comment beside a refusal line still counts.
printf '%s\n' "// the live project is $ID" >> "$root/firebase/rules-tests/_project_guard.js"
# Hits.
printf '%s\n' "final p = '$ID';" > "$root/test/sub/a_test.dart"
printf '%s\n' "const P = '$ID';" > "$root/firebase/rules-tests/b.test.js"
printf '%s\n' "echo $ID" > "$root/tool/c.test.sh"
# Out of scope.
printf '%s\n' "$ID" > "$root/firebase/rules-tests/node_modules/x/index.js"
printf '%s\n' "\"deploy\": \"firebase deploy --project $ID\"" > "$root/firebase/functions/package.json"
printf '%s\n' "echo $ID" > "$root/tool/operator.sh"
printf '%s\n' "echo $ID" > "$root/tool/standards/d.test.sh"
printf '%s\n' "const p = '$ID';" > "$root/lib/main.dart"

out="$(bash "$SCRIPT" "$root")"
code=$?
[ "$code" -eq 0 ] || fail "counter exited $code, expected 0"
last="$(printf '%s\n' "$out" | tail -n 1)"
[ "$last" = "4" ] || fail "counted $last, expected 4"
for site in 'test/sub/a_test.dart:1:' 'firebase/rules-tests/b.test.js:1:' 'tool/c.test.sh:1:' \
  'firebase/rules-tests/_project_guard.js:2:'; do
  printf '%s\n' "$out" | grep -qF "$site" || fail "did not list $site"
done
for site in 'test/flutter_test_config.dart' 'node_modules' 'firebase/functions' 'tool/operator.sh' \
  'tool/standards/d.test.sh' 'lib/main.dart' '_project_guard.js:1:'; do
  printf '%s\n' "$out" | grep -qF "$site" && fail "listed $site, which must not count"
done

# A tree with no hit.
empty="$tmp/empty"
mkdir -p "$empty/test"
printf '%s\n' "const productionFirebaseProjectId = '$ID';" > "$empty/test/flutter_test_config.dart"
out="$(bash "$SCRIPT" "$empty")"
[ "$out" = "0" ] || fail "a tree with only a refusal line printed '$out', expected 0"

echo "PROD_REFS_TEST_OK"
