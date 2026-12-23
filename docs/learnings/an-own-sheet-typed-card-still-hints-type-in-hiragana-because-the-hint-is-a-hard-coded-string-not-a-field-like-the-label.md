---
name: an-own-sheet-typed-card-still-hints-type-in-hiragana-because-the-hint-is-a-hard-coded-string-not-a-field-like-the-label
description: The own-sheet typed card now has a hint field, and the own-sheet say card in type-it form still hints Type in hiragana
metadata:
  type: project
  keywords: [TypedFillProbe, SayCardProbe, Type in hiragana, kTypeAnswerHint, placeholder, hintText, own-sheet card, daily practice card, type-it form, kSayCardTemplate]
  provenance: code-verified
  slug: an-own-sheet-typed-card-still-hints-type-in-hiragana-because-the-hint-is-a-hard-coded-string-not-a-field-like-the-label
  phase: 7
  tags: [flutter, copy, own-sheet, open-ask]
  created: 2026-12-22
---

Phase 6 fixed the instruction line on own-sheet daily cards but left the text box hint. Phase 7 task `seed-2` fixed the hint on the typed card. The phase 6 version of this lesson is stale on that part.

What landed in `lib/components/pages/quiet_room_mastery/probe_widgets.dart`:
- `TypedFillProbe` has a `placeholder` field with the default 'Type in hiragana'. Its `InputDecoration` reads `widget.placeholder`.
- A new constant `kTypeAnswerHint` is 'Type the answer'.
- `lib/components/pages/quiet_room_mastery/session_widget.dart` passes `placeholder: kTypeAnswerHint` from the own-sheet branch.
- `test/own_sheet_items_test.dart` and `test/probe_widgets_test.dart` pin the two hints. The test title was renamed to 'every typed answer box of a course card asks for hiragana in words'.

Still open, parked as an operator ask for the Checkpoint: the own-sheet say card. `session_widget.dart` returns `SayCardProbe` for any probe with `kSayCardTemplate` (line 558), before the own-sheet branch. `ownSheetItems` gives each own-sheet say try that template. Where the browser cannot record, `SayCardProbe` shows its type-it form, and that text box still has the fixed 'Type in hiragana' hint (line 1729). Two audit seats raised this, and the worker report wrongly called that site course-only.

The fork:
- Yes: add a `placeholder` field to `SayCardProbe`, pass `kTypeAnswerHint` from the own-sheet say card, and test it with a non-recording `SpeechService`.
- No: the say card judges the probe's hiragana by sound, and a kanji or romaji answer already routes to Got it or Missed it.

The other literals are course-only: `WordRecallProbe` (line 1267), `SayItProbe` (line 1881) and `lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart` (line 1003). The first sweep missed the say card because the worker judged it by the card name and not by the route. Sweep by the template route, as in [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]].

Grounded on the `_refinery` worktree of the phase 7 run, HEAD at the integration tip `b23ce64` (rung 2). The landed tip `ada0e63` merges that tip. Verify still present before acting: Grep `Type in hiragana` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart`.
