---
name: sheet-eval-read-reply-is-a-hand-port-of-extract-js-reply-repairs
description: "The eval's reply reader copies the server's reply repairs by hand, so both need each change."
metadata:
  type: project
  keywords: [sheet_eval.py, read_reply, _stamp_pages, stampPages, stampUnread, Python port, twin, eval refuses reply, false miss]
  provenance: code-verified
  slug: sheet-eval-read-reply-is-a-hand-port-of-extract-js-reply-repairs
  phase: 1
  tags: [gotcha, pipeline, eval, firebase, sheet-upload-flow]
  created: 2027-01-02
---

`read_reply` in `pipeline/jp/sheet_eval.py` scores a model reply as the server would save it.
It copies `stampIds`, `stampPages` and `stampUnread` of `firebase/sheet_functions/extract.js` by hand.
The server overwrites `pages` and each unread page's `source` before its check.
The first port did not drop the model's own values, so it refused a reply the server saves.
The final run reads each deciding sheet once, so that would record a false miss.
This was fixed before land.

Rule: when a reply repair changes in `extract.js`, change `_stamp_pages` in the same commit.
Count the fields the server overwrites, not only the fields it renames.
If a late fix has a file fence, put both files inside it.

One difference stayed open at land: Python `json.loads` accepts `NaN` and `Infinity`, and `JSON.parse` does not.

See [[a-late-fix-to-a-rule-with-a-twin-in-another-language-must-name-the-twin-in-its-file-fence]].

Verify still present before acting: Grep `def _stamp_pages` and `def _parse_reply` in `pipeline/jp/sheet_eval.py`.
