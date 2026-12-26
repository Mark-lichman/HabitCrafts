#!/usr/bin/env bash
# Test for the fence claims in docs/standards.md (plan
# docs/plans/2026-12-23-standards-enforcement.md, Task 1 late fix).
#
# The tree owns the fence: a folder under lib/ is fenced when it holds an
# analysis_options.yaml, and lib/custom_code holds the seam file itself.
# docs/standards.md restates that list in two places:
#   - the S1 paragraph "The fence is per folder.", with each folder's include
#     line beside it;
#   - the S12 command that counts the comment lines citing a plan ID.
# Both must cover every fenced folder, so a newly fenced folder cannot stay
# out of the doc. The oracle is the tree, never a folder list in a script.
#
# The real doc must pass check_doc. Each changed copy below removes or breaks
# one claim and must fail check_doc, so the check cannot pass by matching
# nothing.
#
# Prints STANDARDS_FENCE_DOC_TEST_OK and exits 0 if every case holds.
# Usage: bash tool/standards_fence_doc.test.sh   (run from the repo root)

set -u

DOC=docs/standards.md
SEAM_DIR=lib/custom_code
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

fail() {
  echo "STANDARDS_FENCE_DOC_TEST_FAILED: $1"
  exit 1
}

[ -f "$DOC" ] || fail "$DOC not found"
[ -f "$SEAM_DIR/analysis_options.yaml" ] || fail "the seam file is not in $SEAM_DIR"

# The fenced folders in the tree: each folder under lib/ that holds an
# analysis_options.yaml, without the seam folder.
fenced_dirs() {
  find lib -name analysis_options.yaml | sed -e 's|/analysis_options\.yaml$||' |
    grep -vxF "$SEAM_DIR" | sort
}

# The include line of the fenced folder $1, as its file states it.
real_include() {
  tr -d '\r' < "$1/analysis_options.yaml" | grep -E '^include: ' | head -n1
}

# The S1 fence paragraph of the doc at $1, joined into one line.
fence_paragraph() {
  tr -d '\r' < "$1" |
    awk '/^\*\*The fence is per folder\.\*\*/ {on=1} on && /^$/ {exit} on' |
    tr '\n' ' '
}

# The S12 command of the doc at $1 that counts the plan ID comment lines.
plan_id_command() {
  tr -d '\r' < "$1" | grep -F "> \`grep -rnE '//.*(PIN-" | head -n1
}

# The lib/ paths in the text $1 that sit in backticks, one per line, with no
# trailing slash.
backtick_paths() {
  printf '%s\n' "$1" | grep -oE '`lib/[^` ]*`' | tr -d '`' | sed -e 's|/$||'
}

# The lib/ path arguments of the command line $1, one per line.
command_paths() {
  printf '%s\n' "$1" | tr ' ' '\n' | grep -E '^lib/' | tr -d '`' | sed -e 's|/$||'
}

# Prints the first pattern in the list $2 that matches the folder $1 as a
# shell glob. Returns 1 if none does.
matching_pattern() {
  local dir="$1" pattern
  while IFS= read -r pattern; do
    [ -n "$pattern" ] || continue
    # shellcheck disable=SC2254
    case "$dir" in
      $pattern) printf '%s\n' "$pattern"; return 0 ;;
    esac
  done <<EOF
$2
EOF
  return 1
}

check_doc() {
  local doc="$1" para command para_paths cmd_paths dir pattern rest stated want
  para="$(fence_paragraph "$doc")"
  [ -n "$para" ] || { echo "$doc has no fence paragraph in S1"; return 1; }
  command="$(plan_id_command "$doc")"
  [ -n "$command" ] || { echo "$doc has no plan ID count command in S12"; return 1; }
  para_paths="$(backtick_paths "$para")"
  cmd_paths="$(command_paths "$command")"

  for dir in $(fenced_dirs); do
    pattern="$(matching_pattern "$dir" "$para_paths")" || {
      echo "$doc S1 does not name the fenced folder $dir"
      return 1
    }
    # The include line the paragraph states for this folder is the first one
    # after the folder's own name.
    rest="${para#*"\`$pattern"}"
    stated="$(printf '%s\n' "$rest" | grep -oE '`include: [^`]+`' | head -n1 | tr -d '`')"
    want="$(real_include "$dir")"
    [ -n "$want" ] || { echo "$dir/analysis_options.yaml has no include line"; return 1; }
    [ "$stated" = "$want" ] || {
      echo "$doc S1 states [$stated] for $dir but its file says [$want]"
      return 1
    }
    matching_pattern "$dir" "$cmd_paths" >/dev/null || {
      echo "$doc S12 command does not search the fenced folder $dir"
      return 1
    }
  done

  matching_pattern "$SEAM_DIR" "$cmd_paths" >/dev/null || {
    echo "$doc S12 command does not search $SEAM_DIR"
    return 1
  }
}

# The oracle must see the fence, or every loop above runs no time.
[ -n "$(fenced_dirs)" ] || fail "the tree has no fenced folder"
fenced_dirs | grep -qxF lib/quiet_room || fail "the tree does not fence lib/quiet_room"
fenced_dirs | grep -qE '^lib/components/pages/[^/]+$' ||
  fail "the tree fences no folder under lib/components/pages"

reason="$(check_doc "$DOC")" || fail "the real doc: $reason"

# Makes the changed copy $1 with the sed script $2, and requires that the
# copy differs from its source and fails check_doc. $3 names the case. The
# source is the real doc, or the doc named in the optional argument $4.
must_fail() {
  local src="${4:-$DOC}"
  test -s "$src" || fail "the source doc is missing or empty: $src"
  sed -E -e "$2" "$src" > "$tmp/$1.md"
  cmp -s "$src" "$tmp/$1.md" && fail "the mutation changed nothing: $3"
  check_doc "$tmp/$1.md" >/dev/null && fail "$3 passed"
  return 0
}

# S1 arms.
must_fail s1_no_paragraph \
  's/^\*\*The fence is per folder\.\*\*/The fence is per folder./' \
  'a doc with no S1 fence paragraph'
S1_NO_DEVICES='s/`lib\/components\/pages\/devices_page\/`//'
must_fail s1_no_devices "$S1_NO_DEVICES" 'an S1 paragraph without devices_page'
must_fail s1_no_glob \
  's/`lib\/components\/pages\/quiet_room_\*`/each Quiet Room/' \
  'an S1 paragraph without the quiet_room_* folders'
must_fail s1_no_shared \
  's/`lib\/quiet_room\/`/the shared folder/' \
  'an S1 paragraph without lib/quiet_room'
must_fail s1_page_include \
  's/\(`include: \.\.\/\.\.\/\.\.\/custom_code/(`include: ..\/..\/custom_code/' \
  'an S1 paragraph with a wrong include line for the page folders'
must_fail s1_shared_include \
  's/`include: \.\.\/custom_code/`include: ..\/..\/custom_code/' \
  'an S1 paragraph with a wrong include line for lib/quiet_room'

# A reflow may wrap the S1 line right after the devices_page span, so no
# space follows it. The reflowed doc must still pass, and the s1_no_devices
# arm must still change it and make it fail.
sed -E -e 's/(`lib\/components\/pages\/devices_page\/`) /\1\n/' "$DOC" > "$tmp/reflowed.md"
grep -qE '`lib/components/pages/devices_page/`$' "$tmp/reflowed.md" ||
  fail "the reflow did not wrap the line after the devices_page span"
reason="$(check_doc "$tmp/reflowed.md")" || fail "the reflowed doc: $reason"
must_fail s1_no_devices_reflowed "$S1_NO_DEVICES" \
  'a reflowed S1 paragraph without devices_page' "$tmp/reflowed.md"

# S12 arms. Each edit applies only to the plan ID count command line.
must_fail s12_no_command \
  "s/^> \`grep -rnE '\/\/\.\*\(PIN-/> \`rg -n '\/\/.*(PIN-/" \
  'a doc with no S12 plan ID count command'
must_fail s12_no_devices \
  '/^> `grep -rnE /s/ lib\/components\/pages\/devices_page//' \
  'an S12 command without devices_page'
must_fail s12_no_glob \
  '/^> `grep -rnE /s/ lib\/components\/pages\/quiet_room_\*//' \
  'an S12 command without the quiet_room_* folders'
must_fail s12_no_shared \
  '/^> `grep -rnE /s/ lib\/quiet_room / /' \
  'an S12 command without lib/quiet_room'
must_fail s12_no_seam \
  '/^> `grep -rnE /s/ lib\/custom_code//' \
  'an S12 command without lib/custom_code'

echo STANDARDS_FENCE_DOC_TEST_OK
