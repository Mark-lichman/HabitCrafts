---
name: a-seed-confirm-with-no-course-grammar-skips-the-v2-import-instead-of-running-it-over-an-empty-grammar
description: "The seed Confirm passes null prefs and null grammar for a no-course account, and no widget test pins the course arm."
metadata:
  type: project
  keywords: [seed confirm, SeedConfirmWidget, seedFromLessons, migrateV2Keys, kV2MigrationFlag, JpGrammarData.loadOrNoCourse, empty grammar, null grammar, v2 import, sheets-only account, row 589]
  provenance: code-verified
  slug: a-seed-confirm-with-no-course-grammar-skips-the-v2-import-instead-of-running-it-over-an-empty-grammar
  phase: 2
  tags: [deviation, test-gap, flutter, navigation-and-journeys]
  created: 2026-12-23
---

Adjudicated row #589 said the seed step Confirm is fixed "with empty grammar when the account has no course".
The landed code does not pass an empty grammar. `SeedConfirmWidget._confirm` in `lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart` passes `prefs: null` and `grammar: null` when `JpGrammarData.loadOrNoCourse()` gives null.
So `seedFromLessons` skips `migrateV2Keys`, and `kV2MigrationFlag` stays unset.

Three audit seats rated this a Nit and left it as a note. The learner sees no difference.
A sheets-only catalog holds no course grammar id, so an empty-grammar import would skip every v2 key anyway. The seed flag also stops a second seed.
The widget header and `docs/japanese-lessons.md` state the rule. Treat it as a ratified deviation of mechanism, not a defect. No ADR was written.

Open gap: `test/seed_confirm_test.dart` has no test for the course arm. It never reads a v2 key or `kV2MigrationFlag`.
If a later change passes `prefs: null, grammar: null` for every account, all tests stay green and Mark's account silently loses the v2 import.
Fix when touching this file: set a mock pref `jp.selfcheck.<a catalog grammar point id>` to `review_needed` with the fixture course, tap Confirm, and expect `store.meta(kV2MigrationFlag)` is not null.
This was an absorb Nit marked phase-close and was not applied before the hold.

Related: [[an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial]].
Grounding: read at the landed tip through the `_refinery` worktree (rung 2, HEAD branch ref equals the threaded tip). The Grep of `seed_confirm_test.dart` for `kV2MigrationFlag` returned zero. Verify still present before acting: Grep `loadOrNoCourse` in `seed_confirm_widget.dart`.

> archived 2026-12-26: resolved — moved to archive
