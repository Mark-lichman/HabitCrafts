---
name: a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff
description: After New moved to studied lessons only, the old intake wording stayed in several places
metadata:
  promoted: dev/2026-12-23-navigation-and-journeys@phase-8
  type: project
  keywords: [shaky deleted, MasteryStatus.fromName, opm-lesson-extraction.md, test_opm_sync, daily intake, starts from the first lesson, kNotQueuedLine, stale copy, comment lag, SeedLessons.isEmpty, seed confirm copy, japanese-lessons.md, straggler, phase-close sweep, old rule wording, side-event kind list, studied lesson comment, emulator list comment, verify command in docs, standards.md, loadString grep, two-hinted reset, typed mirror, extraction_schemas.py, MasteryState, kOneTemplateLine, phaseClose, retired_two_hinted_reset_comment_test, guard test scope, StudyAttempt.spoken_close, directory scan]
  provenance: code-verified
  slug: a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff
  phase: 1
  tags: [docs, copy, plan-mismatch, cascading-impact]
  created: 2026-12-02
---

Rule: when a task changes a rule, grep the old claim by its distinctive phrases across `lib`, `test`, `docs`, `pipeline`, `firebase` and `.github`, then list every hit in the slice or the phase-close sweep. Each task slice lists files, not phrases, so the old claim survives in comments, labels, docs and test titles outside the diff. A user-visible label constant counts as copy. Its test pins the old string, so change both.

Why: this recurred in almost every phase of the learning-mastery, design-update, navigation-and-journeys and standards-enforcement runs. Examples: "daily intake" after New moved to studied lessons only; "four clears", "4th" and "fourth clear" after Learning became 3 credits; "neutral for the two-hinted reset" after the hint reset was removed; `SHAKY` in the Python mirror after `MasteryStatus.shaky` was deleted; a S13 verify command in `docs/standards.md` that pinned a call name; and old S5 and S9 wording in `docs/architecture/` sibling docs.

How to apply, sweep tactics:
- Grep every spelling of the old claim: the number, the old constant name, and the concept words ("reset", "second kind", "clears"), not only one phrase.
- A polish task sweeps the phrases of its own phase. Old-rule phrases from an earlier phase need their own grep arm or an owner. A seeded task with the phrase as its subject closed in one fix round.
- A history comment that quotes the old phrase is still a hit for the gate. Word it without the old phrase.
- Rename test titles and header comments with the label.
- When a note says "no other site restates X", grep X's distinctive words before trusting it.
- A doc's verify command pins a mechanism, not a rule. When the mechanism changes, grep `docs` for the old call name. A counter that parses every call shape (`tool/standards/one_way.dart`) outlives a grep of one call.
- A guard test that scans one directory is a floor, not a sweep. Put each typed mirror of the model (such as `pipeline/extraction_schemas.py`) in a task's Files list, or point a guard at it. The best guard reads the code as the oracle, as `test_opm_status_guard_can_fail` in `pipeline/jp/tests/test_opm_sync.py` and `tool/module_map_placement.test.sh` do.
- A model drawn in two diagrams needs both redrawn, see [[show-english-is-help-in-pick-and-hear-but-free-in-write-and-say]].
- Do not call a removed screen row "removed" until you grep the other screens, see [[signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link]].

Fixed on main: `SHAKY` is gone from `MasteryStatus` in `pipeline/extraction_schemas.py`, `two-hinted` has no hit under `lib` (guarded by `test/retired_two_hinted_reset_comment_test.dart`), Keep-sharp and Warm-up have no hit in `docs/japanese-lessons.md`, and `docs/standards.md` names `one_way.dart`.

Still live on main (verify before acting):
- `lib/components/pages/quiet_room_mastery/drill_recorder.dart` header comment still says "the daily intake".
- `MasteryState.clears` in `pipeline/extraction_schemas.py` still says "Counting clears in the current run, 0 to 4."
- `kOneTemplateLine` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` still reads "One question kind only, so no second kind is needed." No shipped item shows it.
- `docs/japanese-lessons.md` still names `kNewPerDay` in its New-cap prose.
- Noted, not changed: `kNotQueuedShort` on the topic page still says "queue". It promises no arrival.

Related: [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]], [[lesson-doc-must-hold-no-bare-counts]], [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]] and [[a-doc-guard-test-whose-mutation-arms-anchor-on-the-docs-hard-line-wraps-fails-red-on-a-harmless-reflow]].
