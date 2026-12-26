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

Rule: when a task fixes one `maybePop` in a routed screen, sweep every `maybePop` under `lib/components/pages`.
Use `popOrGo(context, fallback)` from `lib/components/pages/quiet_room_grammar/jp_study_kit.dart`. It falls back to a `go` when nothing can pop.
`popOrGo` is a no-op without a router, so plain-Navigator widget tests keep their behavior.

Fixed (#266, phase 1): the lesson, practice and item detail back controls and `SessionWidget._close` now call `popOrGo`. `test/back_to_practice_test.dart` taps the lesson widget's own back arrow with no route below.

Still open:
- `seed_confirm_widget.dart` still awaits `Navigator.of(context).maybePop()` after a confirm. Check it if that page can be the only route.
- `QuietRoomReviewPage` (`review_page.dart`) builds `SessionWidget` with no `onClose`, so the end-card Done falls back to `popOrGo(context, '/')`. Whether Done should go home there was left to the operator.

Heads-up for any course-material move: the lesson-arrow test warms `LessonCatalog.lessons()` through `LessonCatalog.resetForTest()`. A literal grep for tests that read `assets/lessons/*` does not find it, so repoint it with the other catalog consumers.
Verify still present before acting: Grep `maybePop` under `lib/components/pages`. Expect only `popOrGo` itself and `seed_confirm_widget.dart`.
