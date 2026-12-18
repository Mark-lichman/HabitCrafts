---
name: a-same-kana-label-fix-on-one-panel-producer-left-the-daily-practice-producer-and-the-end-card-and-five-list-pages
description: "Task 25 labeled same-kana words only in the lesson session panel, so a late fix covered the daily practice panel and gaps remain elsewhere."
metadata:
  type: project
  keywords: [same kana, sameKanaOf, itemListLabel, itemHeading, TreePanelWidget, tree panel label, daily practice panel, session_widget, end card mastered today, PIN-18, D18, identical rows, homophone]
  provenance: agent-unverified
  slug: a-same-kana-label-fix-on-one-panel-producer-left-the-daily-practice-producer-and-the-end-card-and-five-list-pages
  phase: 6
  tags: [labels, cascading-impact, lessons-and-learning-tree]
  created: 2026-12-18
---

PIN-18 and D18 say two same-kana items must not show as identical rows. Task 25 fixed one producer of the tree panel: `lessonPanelData` and `lessonItemLabel` in `lib/quiet_room/lessons/session_layout.dart`, which use `listLabel`.

`TreePanelWidget` has a second producer, the daily practice in `lib/components/pages/quiet_room_mastery/session_widget.dart`. It built `TreePanelItem(label: itemHeading(item))` and the gain line the same way. `itemHeading` of a course word is its kana only. Two same-kana words showed as identical rows. Both audit seats found it and the worker had named it as a gap. Late fix `p6-latefix-1` (5cf7bc1) routed the panel row, the gain line and the end card Mastered today list through `itemListLabel` with `sameKanaOf`.

Design choices in the late fix:
- The shared-kana set reads `plan.entries`, `stretchEntries` and `catchUpEntries`. A row's label then stays the same before and after "One more" or "Catch up" adds its partner.
- The set is `late final`, because a State field initializer cannot read `widget`.

Gaps the audits recorded and nobody closed at phase 6:
- The end card set covers plan items only. `_loadDayTally` notes every item mastered today, so a same-kana pair with one member outside the plan still lists two identical lines. The PIN-16 test pins that with `findsNWidgets(2)`, so widening the set means changing it.
- The verdict card line `masteredForGoodLine` still uses `itemHeading`.
- Other pages list a word by `itemHeading` alone: `discuss_list_widget.dart`, `lesson_page_widget.dart`, `topics_widget.dart`, `topic_page_widget.dart`, `mastery_debug_widget.dart` and `welcome_back_widget.dart` (fenced in that task). Nobody checked whether two same-kana words can sit together there.

Rule: when a label rule joins a shared widget, grep every producer of that widget's rows and every list that prints items. Fix one producer and the rest stay wrong. Related: [[a-helper-that-flags-shared-kana-must-count-each-item-id-once-because-one-word-sits-in-two-skills]].

Grounding: the landed tip 130eb83 was not readable. Rung 1 failed, because the cwd HEAD was `exp/extraction-lab` and `sameKanaOf` had no hit in its `lib`. Rung 2 failed, because the `_refinery22` entry matched the tip but its worktree was reaped. Facts come from audit rationale at pin 5cf7bc1, not a re-read. Verify still present before acting: Grep `itemListLabel` in `lib/components/pages/quiet_room_mastery/session_widget.dart`.
