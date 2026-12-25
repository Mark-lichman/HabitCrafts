#!/usr/bin/env bash
# Positive control for the hand-written lint fence (docs/standards.md S1).
#
# A fence file that is missing, misspelled or points at the wrong include
# analyzes clean, so a green `flutter analyze` alone proves nothing. This
# script plants one known `unawaited_futures` violation in each fenced folder,
# runs the analyzer on that folder, and expects an `error` line for the rule.
#
# Prints FENCED_ERROR <folder> for each folder whose probe fails, then
# FENCE_CONTROL_OK, and exits 0 if every folder fails on its probe.
# Prints FENCE_CONTROL_FAILED <folder> for each folder whose probe analyzes
# clean, then exits 1. The trap deletes every probe, so a failure or an
# interrupt still leaves the tree clean.
#
# The result lines print together in one write at the end, with progress on
# stderr while the probes run. A reader that stops at the first matching line,
# such as `| grep -q devices_page`, then cannot cut the output short before
# FENCE_CONTROL_OK.
#
# Usage: bash tool/fence_positive_control.sh   (run from the repo root)
# FLUTTER overrides the flutter binary. It defaults to /c/src/flutter/bin/flutter
# when that exists, else `flutter` on PATH (CI).

set -u

if [ -z "${FLUTTER:-}" ]; then
  if [ -x /c/src/flutter/bin/flutter ]; then
    FLUTTER=/c/src/flutter/bin/flutter
  else
    FLUTTER=flutter
  fi
fi

PROBE_NAME="zz_fence_positive_control_probe.dart"

# The fenced folders: the seam itself and every folder that includes it.
folders=(lib/custom_code)
for d in lib/components/pages/quiet_room_* lib/components/pages/devices_page lib/quiet_room; do
  [ -d "$d" ] && folders+=("$d")
done

cleanup() {
  for d in "${folders[@]}"; do
    rm -f "$d/$PROBE_NAME"
  done
}
trap cleanup EXIT INT TERM

failed=0
results=""
for d in "${folders[@]}"; do
  echo "probing $d" >&2
  probe="$d/$PROBE_NAME"
  cat > "$probe" <<'DART'
// Fence positive-control probe. tool/fence_positive_control.sh deletes it.
Future<void> fencePositiveControlProbe() async {
  Future.value(1);
}
DART
  out="$("$FLUTTER" analyze --no-fatal-infos --no-fatal-warnings "$d" 2>&1)"
  rm -f "$probe"
  if printf '%s\n' "$out" | grep -E "^[[:space:]]*error (-|•) .*${PROBE_NAME}:[0-9]+:[0-9]+ (-|•) unawaited_futures[[:space:]]*$" > /dev/null; then
    results+="FENCED_ERROR $d"$'\n'
  else
    results+="FENCE_CONTROL_FAILED $d"$'\n'
    failed=1
  fi
done

if [ "$failed" -ne 0 ]; then
  printf '%s' "$results"
  exit 1
fi
printf '%sFENCE_CONTROL_OK\n' "$results"
