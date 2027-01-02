---
name: a-step-that-renames-ids-before-the-duplicate-check-can-hide-a-repeated-id
description: "A repair step that renames only the first of two equal ids lets the duplicate check pass."
metadata:
  type: project
  keywords: [duplicate id, uniqueness check, normalize before validate, stampPages, part id twice, model reply repair, lean.errors, wrong page]
  provenance: agent-unverified
  slug: a-step-that-renames-ids-before-the-duplicate-check-can-hide-a-repeated-id
  phase: 1
  tags: [pattern, validation, untrusted-input, sheet-upload-flow]
  created: 2027-01-02
---

Audit finding resolved in a fix round before land, recorded as a pattern, not a live instance.

A step added a page prefix to each model part id before `lean.errors()` ran.
It renamed the first part and skipped a repeat of the same id.
The two ids then differed, so the "id twice" check passed.
Every entry that named the id resolved to the first part.
Entries of one page were saved on another page with no error.
The code comment said the validator still refused the repeat, and that was false.
Before the new step, the validator refused the same reply.
No test sent a repeated id.
Three seats missed it in round 1, and the plan-faithfulness seat found it.

Rule: a repair that runs before a validator must keep every condition the validator refuses.
Give a repeat the same new name as the first, so the check still sees two.
Add a test with a repeated id that has no prefix.
A comment that says "the later check still refuses it" needs that test.

The repair exists twice: `stampPages` in `firebase/sheet_functions/extract.js` and `_stamp_pages` in `pipeline/jp/sheet_eval.py`.
See [[sheet-eval-read-reply-is-a-hand-port-of-extract-js-reply-repairs]].
