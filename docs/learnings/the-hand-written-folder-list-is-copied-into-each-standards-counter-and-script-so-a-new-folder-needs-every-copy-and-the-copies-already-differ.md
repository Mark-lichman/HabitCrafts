---
name: the-hand-written-folder-list-is-copied-into-each-standards-counter-and-script-so-a-new-folder-needs-every-copy-and-the-copies-already-differ
description: "The list of hand-written folders is repeated in many counters, scripts and docs, and devices_page was missed in several."
metadata:
  promoted: dev/2026-12-25-standards-enforcement@phase-1
  type: project
  keywords: [hand-written folders, devices_page, fence, adopted-files register, handWrittenRoots, handWrittenFolders, analysis_options, folder list drift]
  provenance: agent-unverified
  slug: the-hand-written-folder-list-is-copied-into-each-standards-counter-and-script-so-a-new-folder-needs-every-copy-and-the-copies-already-differ
  phase: 1
  tags: [standards-enforcement, fence, drift, phase-2-update]
  created: 2026-12-25
---

The set of hand-written folders (every `lib/components/pages/quiet_room_*` folder, `lib/custom_code`, `lib/quiet_room`, `lib/components/pages/devices_page`) is not defined in one place.
Audits found copies in these places:
- `tool/standards/catch_endings.dart` (`handWrittenRoots`, also adds `lib/flutter_flow/quiet_room.dart`)
- `tool/standards/disposal.dart` (`handWrittenFolders`, no `quiet_room.dart`)
- `tool/standards/unreachable.dart` (regexes)
- `tool/fence_positive_control.sh` and `tool/check_lint_counts.sh`
- `docs/architecture/adopted-files.md` (the register)
- the S1 fence sentence and two hand-written measure commands in `docs/standards.md`
- the folder list in `.claude/skills/cto-review/SKILL.md`

`devices_page` sat outside the fence until Task 1 added its own include of the seam file.
Task 1 fixed the scripts and the seam file.
A late fix then fixed S1 and the S12 grep in `docs/standards.md`.
The late-fix pass left two copies for a ruling: the hand-written line-count `find` command in `docs/standards.md` (it reproduced a dated snapshot, so adding the folder broke the stated figures), and the cto-review skill list.

Phase 2 update: the `find` command is fixed. Task 9 dropped the dated line counts and added `lib/components/pages/devices_page` to the command, so `docs/standards.md` now names `devices_page` at lines 14, 22, 49 and 309.
The cto-review skill list is still open. A Grep of `.claude/skills/cto-review/SKILL.md` finds no `devices_page`, and its folder list names only the `quiet_room_*` folders under `lib/components/pages/` (line 50).
A phase 2 audit seat flagged the lesson itself as stale after Task 9, because the first version still called the `find` command open.

Only the `catch_endings.dart` copy has a test that pins it to the register's Hand-written folders table.
The other copies can drift with no failure.

What to do next time:
- When a hand-written folder is added, grep for a sibling folder name such as `quiet_room_` across `tool/`, `docs/` and `.claude/` and update every hit.
- Prefer a test that reads the register table and compares each copy, as `test/tool/catch_endings_test.dart` does for its copy.
- A shared Dart helper was a candidate for the phase-close sweep or the follow-up plan. No task owned it, because each counter owns one file.

Phase 2 grounding: the `docs/standards.md` and `.claude/skills/cto-review/SKILL.md` lines above were read in the `_refinery` worktree on `integration/standards-enforcement/phase-2` (HEAD `78a76be`, the non-base parent of landed tip `881d1ad`, rung 2 by branch). Verify still present before acting: Grep `devices_page` in both files.

Phase 1 provenance note (the other copies above rest on this): referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry had HEAD equal to the tip, but its directory was already reaped. Facts rest on audit findings and gate-audit verdicts at auditSha b9fd6ce3. Verify the files above before acting.
