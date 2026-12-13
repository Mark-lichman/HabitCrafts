---
name: a-resume-after-a-skip-numbers-cards-in-plan-order-so-a-skipped-card-can-change-its-place-number
description: "A session resumed at a skipped card returning numbers the cards in plan order, so a place number can differ from the live one"
metadata:
  type: project
  keywords: [SectionNumbers, SectionNumbers.resumed, place number, Practice 3 of 5, skip requeue, requeued entry, resume numbering, relaunch, issue 390]
  provenance: code-verified
  slug: a-resume-after-a-skip-numbers-cards-in-plan-order-so-a-skipped-card-can-change-its-place-number
  phase: 2
  tags: [quiet-room, session, numbering, edge-case]
  created: 2026-12-12
---

`SectionNumbers` (issue #390) gives each card the next number of its part the first time it shows. A card keeps that number when it comes back. A part's total counts different items.

A live session and a resumed session can number differently. `SectionNumbers.resumed(plan, index)` numbers the cards before `index` in plan order. Then it numbers each entry a skip moved past `index`.

Example: plan [A, C, B'] where B was skipped, then the app relaunches at B'. The live session showed B as 2 of 3 and C as 3 of 3. The resume gives C 2 and B' 3.

Cards still never share a number inside the resumed session. A wrong re-ask keeps its number across a relaunch. Only a skip, then a relaunch before the card returns, changes a number. The audit left this as a note and the code comment says the numbers are those of a session resumed there.

Rule: if you add a test for numbering, build the live order and the resumed order separately. Do not assert they match after a skip.

Verify still present before acting: Grep `factory SectionNumbers.resumed` in `lib/components/pages/quiet_room_mastery/session_widget.dart` (found at line 230 @ phase 2).

Grounding: landed tip 5291fc3, read through the refinery worktree whose HEAD equals the tip (rung 2).
