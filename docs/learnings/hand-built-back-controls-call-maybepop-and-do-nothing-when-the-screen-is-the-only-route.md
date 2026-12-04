---
name: hand-built-back-controls-call-maybepop-and-do-nothing-when-the-screen-is-the-only-route
description: A back arrow or Done button that calls maybePop does nothing after a reload or a direct link
metadata:
  type: project
  keywords: [popOrGo, maybePop, back arrow, Done button, only route, direct load, reload, issue 266, QuietRoomPracticeWidget, SessionWidget _close, item_detail_widget, go router]
  provenance: code-verified
  slug: hand-built-back-controls-call-maybepop-and-do-nothing-when-the-screen-is-the-only-route
  phase: 1
  tags: [navigation, web, back-button, residual]
  created: 2026-12-01
---

On web a reload or a link opens a routed screen with no route below it. `Navigator.maybePop()` then does nothing, and the learner has no way out.
Phase 1 task seed-3 (#266) added `popOrGo(context, fallback)` in `lib/components/pages/quiet_room_grammar/jp_study_kit.dart`. It falls back to a `go` when nothing can pop.
It fixed the Back to practice bar, `QrStudyScaffold` and the word-card arrow in `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`.

The operator ruled #266 as "back controls do nothing with no route below". The slice named only the lesson screens.
At the task-3 land these sites still called `maybePop()`, and the audit absorbed them to the phase-close sweep:
- the arrow in `lib/components/pages/quiet_room_practice/quiet_room_practice_widget.dart`, a registered route with a `lesson` param
- the `_close` fallback in `lib/components/pages/quiet_room_mastery/session_widget.dart`, which the end-card Done calls
- the twin in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`

Update at the Phase 1 integrated tip `d6c15bb2b68d0c675096d830d493d2bfc3a0c456` (refinery worktree rung, HEAD equal to that tip):
all three sites now call `popOrGo(context, ...)`. Only `seed_confirm_widget.dart` still awaits `maybePop()`.
Task seed-14 also added the missing test: `test/back_to_practice_test.dart` taps `QuietRoomLessonWidget`'s own back arrow with no route below.

The session case got worse with seed-3. Back to practice now lands on `/quietRoomReview` when no route is below, and Done there does nothing.
`QuietRoomReviewPage` builds `SessionWidget` with no `onClose`. A question on whether Done should also go home was left to the operator.
`seed_confirm_widget.dart` also awaits `maybePop()` after a confirm. Check it if the page can be the only route.

The second gap, no test on the lesson widget's own arrow, is closed by that seed-14 test.
Rule: sweep every `maybePop` in a routed screen when a task fixes one. `popOrGo` is a no-op without a router, so plain-Navigator widget tests keep their behavior.

Heads-up for the course-material move: the new lesson-arrow test warms `LessonCatalog.lessons()` through `LessonCatalog.resetForTest()`, as `test/quiet_room_lesson_test.dart` does. A literal grep for tests that read `assets/lessons/*` does not find it. Repoint it with the other catalog consumers.
Verify still present before acting: Grep `maybePop` under `lib/components/pages` @ phase 1 (tip d6c15bb). Expect only `popOrGo` itself and `seed_confirm_widget.dart`.
