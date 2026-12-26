---
name: a-same-kana-label-fix-on-one-panel-producer-left-the-daily-practice-producer-and-the-end-card-and-five-list-pages
description: "Task 25 labeled same-kana words only in the lesson session panel, so a late fix covered the daily practice panel and gaps remain elsewhere."
metadata:
  type: project
  keywords: [same kana, sameKanaOf, itemListLabel, itemHeading, TreePanelWidget, tree panel label, daily practice panel, session_widget, end card mastered today, PIN-18, D18, identical rows, homophone]
  provenance: code-verified
  slug: a-same-kana-label-fix-on-one-panel-producer-left-the-daily-practice-producer-and-the-end-card-and-five-list-pages
  phase: 6
  tags: [labels, cascading-impact, lessons-and-learning-tree]
  created: 2026-12-18
---

PIN-18 and D18 say two same-kana items must not show as identical rows. Task 25 fixed one producer of the tree panel: `lessonPanelData` and `lessonItemLabel` in `lib/quiet_room/tree/session_layout.dart`, which use `listLabel`.

`TreePanelWidget` has a second producer, the daily practice in `lib/components/pages/quiet_room_mastery/session_widget.dart`. It labeled the panel row and the gain line with `itemHeading(item)`, which for a course word is its kana only. Two same-kana words showed as identical rows. Late fix `p6-latefix-1` (5cf7bc1) routed the panel row, the gain line and the end card Mastered today list through `itemListLabel` with `sameKanaOf`.

Design choices in the late fix:
- The shared-kana set reads `plan.entries`, `stretchEntries` and `catchUpEntries`. A row's label then stays the same before and after "One more" or "Catch up" adds its partner.
- The set is `late final _sameKana`, because a State field initializer cannot read `widget`.

Fixed later: `_masteredLabels` now builds its set with `sameKanaOf` over the session items plus every item mastered today (`seed-1`, 313aa85), so the end card covers a pair with one member outside the plan.

Gaps still open in `session_widget.dart`:
- Split from that fix: `_listLabel` still uses the session-only `_sameKana`, and it feeds the panel row and the `_tree.addGain` gain line. A plan item whose kana twin was mastered earlier outside the plan can read bare in Newest gains and with its meaning on the end card. To close it, give `_listLabel` the wider set and re-pin the PIN-16 test.
- The verdict card line `masteredForGoodLine(heading)` still takes `itemHeading`.
- Other pages list a word by `itemHeading` alone: `discuss_list_widget.dart`, `topics_widget.dart`, `topic_page_widget.dart` and `mastery_debug_widget.dart`. Nobody checked whether two same-kana words can sit together there.

Rule: when a label rule joins a shared widget, grep every producer of that widget's rows and every list that prints items. Fix one producer and the rest stay wrong. Related: [[a-helper-that-flags-shared-kana-must-count-each-item-id-once-because-one-word-sits-in-two-skills]].

Verify still present before acting: Grep `_listLabel` and `_masteredLabels` in `lib/components/pages/quiet_room_mastery/session_widget.dart`.
