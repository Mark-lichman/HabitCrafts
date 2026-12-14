---
name: a-sweep-that-qualifies-a-claim-by-grepping-fixed-phrases-misses-spelling-twins-and-a-false-exclusion-reason
description: "Three sweeps of the claim that the course is never in the repo each left twins in other wording, and one still stands in the journeys doc."
metadata:
  type: project
  keywords: [doc sweep, stale claim, course never in the repo, starter course, grep phrases, spelling twin, exclusion reason, phase close polish, late fix, journeys.md J18, comment sweep, qualify claim]
  provenance: code-verified
  slug: a-sweep-that-qualifies-a-claim-by-grepping-fixed-phrases-misses-spelling-twins-and-a-false-exclusion-reason
  phase: 3
  tags: [onboarding, docs, sweep, polish, cascading-impact]
  created: 2026-12-13
---

Task 6 put the starter course in the repo, and Task 7 loads it for an account with no course.
That made every "the course is never in the repo" and "the app loads the course from the account" claim partly false.
The fix was to qualify each claim: "an account's own course".

Phase 3 swept this in three passes. Each pass left twins.
- The late fix (`p3-latefix-1`) fixed two files. Audit then found `tool/replay_report.dart` and the `lesson_catalog.dart` lead-in.
- The first polish pass fixed `course_upload.py` and docs. Audit then found `pipeline/jp/publish.py`, `docs/japanese-lessons.md`, the runbook bullet, the module map and test headers.
- The second polish pass was told to skip `lib/quiet_room/course_cache_web.dart`, because "the cache holds only account courses". That reason was false: `_loadMaterials` writes the joined starter and sample course into the same cache. Audit caught it.

Why it repeats:
- Each sweep greps a fixed list of phrases. A twin in other words does not match. Example: "The course loads from the account, not from the app bundle" in `docs/testing/journeys.md` (J18, assertion 1).
- An exclusion reason is a claim too. Check it against the code before you leave a file out.
- A second twin often sits in a sibling of the file you just fixed: `publish.py` beside `course_upload.py`, the test headers beside the fixtures.

Live instance at the phase 3 tip: `docs/testing/journeys.md` line 451 still reads "The course loads from the account, not from the app bundle." A tester who runs J18 on a starter-only account sees it fail. The audit marked it absorb for the phase close. Verify still present before acting.

What to do:
- Grep by meaning, not by one phrase: `app bundle`, `from the account`, `never in the repo`, `never enters the repo`, `signed-in account`, `sees no course`.
- Include `docs/testing/`, `tool/`, `pipeline/`, `test/` headers and `lib/` comments.
- Test each "excluded" file's reason with one Grep before you skip it.
- Qualify the claim with the same words in every file: "an account's own course".

Locate-cue: verify still present before acting. Found `docs/testing/journeys.md:451` @ phase 3. `pipeline/jp/publish.py` and `tool/replay_report.dart` carry the qualified wording at the same tip. Read in the `_refinery` worktree on `integration/onboarding/phase-3` (HEAD `01c02e5`, the non-base parent of landed tip `097e744`), rung 2 by branch not exact SHA.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]], [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]].
