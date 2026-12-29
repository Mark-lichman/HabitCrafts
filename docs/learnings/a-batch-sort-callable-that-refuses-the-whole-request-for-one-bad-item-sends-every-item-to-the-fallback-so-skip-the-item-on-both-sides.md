---
name: a-batch-sort-callable-that-refuses-the-whole-request-for-one-bad-item-sends-every-item-to-the-fallback-so-skip-the-item-on-both-sides
description: "Pattern, one untitled table made sortSheetSkills refuse the whole sort, so each bad item must cost only itself."
metadata:
  type: project
  keywords: [sortSheetSkills, skills.js, checkInput, invalid-argument, whole request refused, untitled table, LeanTable title, MAX_FIELD_CHARS, MAX_SORT_ITEMS, MAX_SORT_CHARS, positional reply, padding, sheet skill fallback, vetted subject gate, client only]
  provenance: agent-unverified
  slug: a-batch-sort-callable-that-refuses-the-whole-request-for-one-bad-item-sends-every-item-to-the-fallback-so-skip-the-item-on-both-sides
  phase: 2
  tags: [pattern, firebase, ai-sort, two-trees-and-design-gaps]
  created: 2026-12-28
---

Audit finding resolved in a fix round before land, recorded as pattern, not live instance. I did not re-read the landed tip.

The defect: the AI sort callable (`sortSheetSkills`) validated every item and threw `invalid-argument` for the whole request if one item had a blank surface or a field over the cap. The app sends each lesson item's label as its surface. A lean table's title is optional, and it reads as an empty string. So one untitled table sent every item of the sheet to the sheet skill, with no message. The link still saved, so the guardrail "a failed AI sort never blocks a link" held, but End state 16 failed for a common sheet shape. Four audit seats found it in round 1.

The fix, in the pinned `cfb5759` and `87aa7ad` rounds:
- The client leaves out an item with a blank label and meaning, and cuts each field to the server cap.
- The server maps an unreadable item to null and keeps the reply positional, and a total character budget (`MAX_SORT_CHARS`) nulls the items past it. A security seat had priced an unbounded request at tens of millions of input tokens per account per month.
- The cap value lives in Dart and in JS. A regex test in `test/skill_mapping_test.dart` pins them together.

Pattern: in a batch call over user content, one bad item must cost one item. Filter it on the client, null it on the server, and bound the whole request with a total budget, not only per-field caps. A simplicity seat judged the server null path unreachable from the app, and kept it as defense in depth.

Two points left as notes:
- The server pads or cuts a short model reply to the item count, so a client length check on the reply cannot fire. A model that skips one entry shifts later items onto wrong goals. The seat asked whether to fail the sort instead. The inputs show no ruling.
- The vetted-subject rule (Japanese only) holds only in the app, because the callable gets no subject. Sign-in, the monthly cap and the item caps bound the cost.

Related: [[an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone]].

Grounding: rung 1 failed (cwd HEAD was `exp/extraction-lab`). Rung 2 found the `_refinery` entry at tip 74c187e, but its worktree directory was reaped. Rung 4: pinned audit verdicts only. Verify before acting: Grep `checkInput` in `firebase/sheet_functions/skills.js`.
