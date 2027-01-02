---
name: a-damaged-page-hides-an-empty-model-reply-so-the-sheet-goes-to-review
description: "A server-listed unread page stops the empty check for the pages the model did get."
metadata:
  type: project
  keywords: [nothingFound, stampUnread, empty sheet, failure empty, review with no items, damaged page, unruled, extract.js]
  provenance: code-verified
  slug: a-damaged-page-hides-an-empty-model-reply-so-the-sheet-goes-to-review
  phase: 1
  tags: [gotcha, firebase, functions, open-question, sheet-upload-flow]
  created: 2027-01-02
---

`extractSheet` in `firebase/sheet_functions/extract.js` runs `stampUnread` before `nothingFound`.
`stampUnread` adds the server's unread pages to the reply.
`nothingFound` is true only if no page is unread.
Take a damaged page 1 and a model reply of `{"sheets": []}` for page 2.
The sheet goes to `review`, and page 2 has no entry and no unread mark.
With no damaged file, the same reply fails as `empty`.
No audit seat found a test for this reply.

Two audit rounds put it to the operator as a question.
The choice is to fail as `empty`, or to keep `review` so the learner can retake page 1.
The phase 1 audit record holds no ruling.
Do not change the order without one.

Verify still present before acting: Grep `stampUnread(doc, pages)` and `nothingFound` in `firebase/sheet_functions/extract.js`.
