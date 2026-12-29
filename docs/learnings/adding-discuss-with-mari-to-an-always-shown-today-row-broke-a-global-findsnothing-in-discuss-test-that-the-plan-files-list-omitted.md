---
name: adding-discuss-with-mari-to-an-always-shown-today-row-broke-a-global-findsnothing-in-discuss-test-that-the-plan-files-list-omitted
description: "The Today tools row shows Discuss with Mari at any count, so a global findsNothing on that text in discuss_test.dart failed."
metadata:
  type: project
  keywords: [Discuss with Mari, kDiscussWithMari, tools row, today-card, textContaining, findsNothing, discuss_test.dart, plan Files list, scope a finder]
  provenance: code-verified
  slug: adding-discuss-with-mari-to-an-always-shown-today-row-broke-a-global-findsnothing-in-discuss-test-that-the-plan-files-list-omitted
  phase: 3
  tags: [test-scope, plan-files-list]
  created: 2026-12-28
---

Task 3.2 put Conjugation, Verb pairs, Numbers and counters and Discuss with Mari in a tools row under the Daily practice card on Today.
The row links the Discuss list at any mark count.
`test/discuss_test.dart` checked that Today showed no Discuss link at zero marks, with a global `textContaining(kDiscussWithMari)` and `findsNothing`.
That check would fail once the row drew the text.
The plan's Files list for Task 3.2 did not name `test/discuss_test.dart`.
The worker scoped the check to the `today-card` key and reported the edit as a disclosed call.

Two gotchas:
- Before you list Files for a task that shows old text in a new always-visible place, grep `test/` for the text, not just the widget's own test files.
- A finder scoped under a key only guards what that key contains. The same task scoped a Welcome back check to the `welcome-back-card` key in `test/quiet_room_today_tonight_test.dart`. The counted Discuss link is a sibling of that card in the layout. So the scoped line cannot fail. The key-based `kTonightDiscussKey` check beside it carries the real guard.

Related: [[splitting-a-screen-into-pages-leaves-findsnothing-checks-on-the-moved-key-that-can-no-longer-fail]].

Locate cue, verify still present before acting: the scoped `today-card` descendant check near line 434 of `test/discuss_test.dart` @ phase 3 land.
