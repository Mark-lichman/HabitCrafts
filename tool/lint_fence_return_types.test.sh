#!/usr/bin/env bash
# Test that the fence makes a missing return type fatal (docs/standards.md S1,
# docs/plans/2026-12-23-standards-enforcement.md, Task 8).
#
# lib/custom_code/analysis_options.yaml sets always_declare_return_types to
# `error`. This test plants `foo() => 1;` in a scratch folder inside
# lib/custom_code, runs the analyzer the way CI does (warnings and infos not
# fatal), and checks two things:
# 1. The analyzer exits nonzero.
# 2. It reports the planted line as an `error` for always_declare_return_types.
# The scratch folder is removed on exit, pass or fail.
#
# Prints LINT_FENCE_RETURN_TYPES_OK and exits 0 if both hold.
# Usage: bash tool/lint_fence_return_types.test.sh   (run from the repo root)
# FLUTTER overrides the flutter binary, as in tool/check_lint_counts.sh.

set -u

if [ -z "${FLUTTER:-}" ]; then
  if [ -x /c/src/flutter/bin/flutter ]; then
    FLUTTER=/c/src/flutter/bin/flutter
  else
    FLUTTER=flutter
  fi
fi

fail() {
  echo "LINT_FENCE_RETURN_TYPES_FAILED: $1"
  exit 1
}

[ -d lib/custom_code ] || fail "run from the repo root"

scratch="lib/custom_code/lint_fence_scratch_$$"
trap 'rm -rf "$scratch"' EXIT INT TERM
mkdir -p "$scratch" || fail "could not create $scratch"
printf 'foo() => 1;\n' > "$scratch/planted.dart"

out="$("$FLUTTER" analyze --no-fatal-infos --no-fatal-warnings "$scratch" 2>&1)"
code=$?
out="$(printf '%s\n' "$out" | tr -d '\r')"
printf '%s\n' "$out" | tail -n 5

[ "$code" -ne 0 ] || fail "analyzer exited 0 on a function with no return type"
# Windows prints ' - ' between fields. Linux prints a bullet ' • '.
printf '%s\n' "$out" | grep -qE '^[[:space:]]*error (-|•) .* (-|•) always_declare_return_types[[:space:]]*$' ||
  fail "no error line for always_declare_return_types"

echo "LINT_FENCE_RETURN_TYPES_OK"
