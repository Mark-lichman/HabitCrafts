---
name: signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link
description: A study link added to the Japanese home alone never reaches a signed-in learner
metadata:
  type: project
  keywords: [JapaneseQuietLinks, _quietLinks, QuietRoomTodayWidget, QuietRoomJapaneseWidget, signed in home, quiet links, Study record, Discuss with Mari, drift guard, appStateNotifier.loggedIn, issue 265]
  provenance: code-verified
  slug: signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link
  phase: 1
  tags: [navigation, plan-mismatch, drift]
  created: 2026-12-01
---

The router serves the Japanese home only to a signed-out visitor. A signed-in learner lands on Today at `/`, at the home-page route and in the error builder (`lib/flutter_flow/nav/nav.dart`).
So the Study record, drills and Discuss list links on the Japanese home were unreachable for the signed-in owner. That was the #265 symptom.

Phase 1 task seed-2 added `JapaneseQuietLinks` to `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, under the Daily lesson card.
It repeats the labels, routes and mode params of `_quietLinks` in `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`.

Three things stay open:
1. No test ties the two link lists together. A link added to the home alone, for example by plan Tasks 11 and 12, drops off the signed-in Today again.
2. The Today copy shows the plain Discuss label, with no mark count. The omission was deliberate and meets the slice floor.
3. The links sit in the loaded branch only. While the habits stream loads or fails, Today shows a spinner or a problem card and no links. An operator question on this was left open.

Rule: when a task adds an entry point to the Japanese home, add it to `JapaneseQuietLinks` too, or share one list between the two screens.
The weak test `test/quiet_room_today_links_test.dart` measures the card title Text, not `DailyLessonCard`. Use the card rect for an "under the card" claim.

Phase 3 recurrence (read at `508225b`, the second parent of landed merge `efbdc75`): plan Tasks 11 and 12 changed only the Japanese home. It gained the one card count with its parts, "Done. Close the app.", what the lesson moved, the Extra practice card, the study nights line and the core skills panel.
The signed-in Today screen got none of it. Its Daily lesson card still calls `openReviewSession` (`quiet_room_today_widget.dart` line 657) and `_dayDots` still draws the 14-dot row there. D6 says no session dots and the guardrail says no streaks anywhere, yet this row stays.
The audit raised it as an operator question and no plan task covers the signed-in screen. The Phase 0 device check and the #265 fix show a signed-in learner, so he may never meet Tonight's changes.
Rule: before you call a home-screen change done, grep which route serves each user state (`lib/flutter_flow/nav/nav.dart`) and list the screens the change misses.

Verify still present before acting: Grep `class JapaneseQuietLinks` and `Widget _quietLinks` @ phase 1 (tip 836f0f7).

> archived 2026-12-23: resolved — moved to archive
