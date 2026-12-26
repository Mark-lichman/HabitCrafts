#!/usr/bin/env bash
# Test for the placement map in docs/architecture/02-module-map.md.
#
# S5 of docs/standards.md owns the rule for where logic goes. The module map
# restates that rule under "Where new code belongs", and docs/standards.md
# sends a reader to the map. So the map must agree with S5: shared hand-written
# logic goes to lib/quiet_room/, and actions.dart and custom_functions.dart
# serve generated-side logic only.
#
# The real map must pass check_map. Each changed copy below restores one stale
# form and must fail check_map, so the check cannot pass by matching nothing.
#
# Prints MODULE_MAP_PLACEMENT_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/module_map_placement.test.sh   (run from the repo root)

set -u

MAP=docs/architecture/02-module-map.md
STANDARDS=docs/standards.md
HEADING='## Where new code belongs'
SHARED='**Shared hand-written logic, the logic more than one screen uses** → `lib/quiet_room/` (S5)'
GENERATED='`actions/actions.dart` and `flutter_flow/custom_functions.dart` stay the home for'
ONLY='generated-side logic only (S5)'
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "MODULE_MAP_PLACEMENT_TEST_FAILED: $1"
  exit 1
}

# Prints the section of the file at $1 that starts at the heading $2 and ends
# before the next "## " heading. Each bullet prints as one line, with its
# indented continuation lines joined to it.
section_bullets() {
  tr -d '\r' < "$1" | awk -v heading="$2" '
    $0 == heading { inside = 1; next }
    inside && /^## / { inside = 0 }
    !inside { next }
    /^- / { if (line != "") print line; line = $0; next }
    /^  [^ ]/ && line != "" { sub(/^  /, " "); line = line $0; next }
    { if (line != "") print line; line = "" }
    END { if (line != "") print line }
  '
}

# Prints the reason and returns 1 if the placement map at $1 disagrees with S5.
check_map() {
  local bullets
  bullets="$(section_bullets "$1" "$HEADING")"
  if [ -z "$bullets" ]; then
    echo "the placement section holds no bullet"
    return 1
  fi
  if printf '%s\n' "$bullets" | grep -E '→.*actions/actions\.dart' > /dev/null; then
    echo "a bullet sends new code to actions/actions.dart"
    return 1
  fi
  if printf '%s\n' "$bullets" | grep -E '→.*custom_functions\.dart' > /dev/null; then
    echo "a bullet sends new code to custom_functions.dart"
    return 1
  fi
  if ! printf '%s\n' "$bullets" | grep -E 'more than one screen.*→ `lib/quiet_room/`' > /dev/null; then
    echo "no bullet sends shared logic to lib/quiet_room/"
    return 1
  fi
  if printf '%s\n' "$bullets" | grep -F 'actions/actions.dart' | grep -vF 'generated-side logic only' | grep -q .; then
    echo "a bullet names actions/actions.dart without the generated-side limit"
    return 1
  fi
  if printf '%s\n' "$bullets" | grep -F 'custom_functions.dart' | grep -vF 'generated-side logic only' | grep -q .; then
    echo "a bullet names custom_functions.dart without the generated-side limit"
    return 1
  fi
  if ! printf '%s\n' "$bullets" | grep -F 'actions/actions.dart' | grep -qF 'generated-side logic only'; then
    echo "no bullet limits actions/actions.dart to generated-side logic"
    return 1
  fi
  if ! printf '%s\n' "$bullets" | grep -F 'custom_functions.dart' | grep -qF 'generated-side logic only'; then
    echo "no bullet limits custom_functions.dart to generated-side logic"
    return 1
  fi
  return 0
}

# S5 is the source. If S5 changes, this test stops and the map needs a new read.
s5="$(tr -d '\r' < "$STANDARDS" | awk '
  /^## S5\. / { inside = 1; next }
  inside && /^## / { inside = 0 }
  inside { printf "%s ", $0 }
' | tr -s ' ')"
[ -n "$s5" ] || fail "$STANDARDS has no S5 section"
printf '%s\n' "$s5" | grep -qF 'the logic more than one screen uses, goes to `lib/quiet_room/`' ||
  fail "S5 no longer sends shared hand-written logic to lib/quiet_room/, so read the map again"
printf '%s\n' "$s5" | grep -qF '`lib/flutter_flow/custom_functions.dart` and `lib/actions/actions.dart` stay the home for generated-side logic only' ||
  fail "S5 no longer limits custom_functions.dart and actions.dart to generated-side logic, so read the map again"

# The strings the changed copies edit must stand in the real map.
grep -qF "$SHARED" "$MAP" || fail "$MAP lost the shared logic bullet the changed copies edit"
grep -qF "$GENERATED" "$MAP" || fail "$MAP lost the generated-side bullet the changed copies edit"
grep -qF "$ONLY" "$MAP" || fail "$MAP lost the generated-side limit the changed copies edit"

# 1. The real map.
reason="$(check_map "$MAP")" || fail "real map: $reason"

# Writes a copy of the map with the fixed string $2 replaced by $3 to $1.
changed_copy() {
  awk -v from="$2" -v to="$3" '{
    i = index($0, from)
    if (i > 0) { $0 = substr($0, 1, i - 1) to substr($0, i + length(from)) }
    print
  }' "$MAP" > "$1"
  cmp -s "$MAP" "$1" && fail "changed copy $1 equals the real map"
}

must_fail() {
  local reason
  if reason="$(check_map "$1")"; then
    fail "$2 passed the check"
  fi
  [ "$reason" = "$3" ] || fail "$2 failed for the wrong reason: $reason"
}

# 2. The retired shared logic bullet.
changed_copy "$tmp/shared.md" "$SHARED" '**Logic used by more than one screen** → `actions/actions.dart`'
must_fail "$tmp/shared.md" "the retired shared logic bullet" \
  "a bullet sends new code to actions/actions.dart"

# 3. The retired pure computation bullet, added beside the current bullets.
changed_copy "$tmp/pure.md" "$ONLY" "$ONLY
- **Pure computation** → \`flutter_flow/custom_functions.dart\`"
must_fail "$tmp/pure.md" "the retired pure computation bullet" \
  "a bullet sends new code to custom_functions.dart"

# 4. The shared logic bullet removed.
changed_copy "$tmp/noshared.md" "- $SHARED" ''
must_fail "$tmp/noshared.md" "a map with no shared logic bullet" \
  "no bullet sends shared logic to lib/quiet_room/"

# 5. The shared logic bullet sent to another folder.
changed_copy "$tmp/otherfolder.md" '→ `lib/quiet_room/` (S5)' '→ `components/` (S5)'
must_fail "$tmp/otherfolder.md" "a shared logic bullet with another folder" \
  "no bullet sends shared logic to lib/quiet_room/"

# 6. The generated-side limit removed from the wrapped bullet.
changed_copy "$tmp/nolimit.md" "$ONLY" 'shared logic (S5)'
must_fail "$tmp/nolimit.md" "a bullet with no generated-side limit" \
  "a bullet names actions/actions.dart without the generated-side limit"

# 7. A second bullet that names custom_functions.dart with no limit.
changed_copy "$tmp/second.md" "$ONLY" "$ONLY
- Pure computation lives in \`flutter_flow/custom_functions.dart\`"
must_fail "$tmp/second.md" "a second custom_functions.dart bullet with no limit" \
  "a bullet names custom_functions.dart without the generated-side limit"

# 8. The generated-side bullet removed.
changed_copy "$tmp/nogenerated.md" "- $GENERATED" ''
changed_copy_2="$tmp/nogenerated2.md"
awk -v from="  $ONLY" '$0 != from' "$tmp/nogenerated.md" > "$changed_copy_2"
cmp -s "$tmp/nogenerated.md" "$changed_copy_2" && fail "changed copy $changed_copy_2 kept the limit line"
must_fail "$changed_copy_2" "a map with no generated-side bullet" \
  "no bullet limits actions/actions.dart to generated-side logic"

# 9. The placement section emptied of bullets.
awk -v heading="$HEADING" '
  $0 == heading { inside = 1; print; next }
  inside && /^## / { inside = 0 }
  inside && (/^- / || /^  /) { next }
  { print }
' "$MAP" > "$tmp/empty.md"
must_fail "$tmp/empty.md" "a placement section with no bullet" \
  "the placement section holds no bullet"

echo "MODULE_MAP_PLACEMENT_TEST_OK"
