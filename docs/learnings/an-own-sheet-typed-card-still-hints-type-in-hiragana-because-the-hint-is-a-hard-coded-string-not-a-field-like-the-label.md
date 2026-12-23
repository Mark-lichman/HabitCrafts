---
name: an-own-sheet-typed-card-still-hints-type-in-hiragana-because-the-hint-is-a-hard-coded-string-not-a-field-like-the-label
description: The own-sheet typed card has its own label but its text box hint still says Type in hiragana
metadata:
  type: project
  keywords: [TypedFillProbe, Type in hiragana, kTypeAnswerLabel, hintText, own-sheet card, daily practice card, build tiles answer, typed fill, placeholder]
  provenance: code-verified
  slug: an-own-sheet-typed-card-still-hints-type-in-hiragana-because-the-hint-is-a-hard-coded-string-not-a-field-like-the-label
  phase: 6
  tags: [flutter, copy, own-sheet, open-ask]
  created: 2026-12-22
---

The phase 6 polish task fixed the instruction line on own-sheet daily cards. `lib/components/pages/quiet_room_mastery/session_widget.dart` passes `kTypeAnswerLabel` ("Type the answer") to `TypedFillProbe`.

The text box under it still shows a fixed hint. `TypedFillProbe` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` sets `InputDecoration(hintText: 'Type in hiragana')` (line 916). The widget has a `label` field and no hint field.

Why it matters: an own-sheet typed try can hold an answer that is not hiragana. A build-tiles try, for example, takes `tiles.join()` as its answer. The hint then tells the learner the wrong thing. The lesson session already says "Type the missing part".

State at landed tip `66e120e`: audit seats marked it `absorb`, and the polish task left it for a ruling. It needs a new field and a test. No test pins the hint. `test/own_sheet_items_test.dart` asserts the label only.

Fix idea: add a `placeholder` field to `TypedFillProbe` with the default 'Type in hiragana'. Pass a new `kTypeAnswerHint` from the own-sheet branch of `session_widget.dart`. Assert `hintText` in `test/own_sheet_items_test.dart`.

Sweep note: the same literal sits in three more places in `probe_widgets.dart` (lines 1257, 1719, 1871) and in `quiet_room_speak_widget.dart`. Decide per site whether an own-sheet card can reach it. See [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]].

Grounded on the `_refinery` worktree of this run, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `Type in hiragana` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart`.
