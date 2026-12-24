---
name: a-late-fix-to-a-rule-with-a-twin-in-another-language-must-name-the-twin-in-its-file-fence
description: "A late fix to lean.py warnings() left lean.js unchanged because the fence omitted it, and the audit rejected the fix."
metadata:
  type: project
  keywords: [late fix, fence, lean.py, lean.js, warnings, pattern.keys, fixed tail, PIN-10, validator twin, lean_cases.json, shared case, Node Python validators agree]
  provenance: agent-unverified
  slug: a-late-fix-to-a-rule-with-a-twin-in-another-language-must-name-the-twin-in-its-file-fence
  phase: 1
  tags: [pattern, war, late-fix, validation, sheet-upload-and-extraction]
  created: 2026-12-19
---

Late fix p1-latefix-1 changed `warnings()` in `pipeline/jp/lean.py` to test every alternative in `pattern.keys`, not only `pattern.key`. The Node port `firebase/sheet_functions/lean.js` still read only `pattern.key`.
The fence of the fix listed `lean.js`, `lean.test.js`, `lean_cases.json` and `test_lean_cases.py` as off limits. The worker could not port the rule, and said so. The audit rated this Major and the late fix was rejected (`late-fix:rejected`). The phase landed anyway.

Why it matters:
- `extract.js` calls `lean.warnings(doc)` on the cloud path a learner's upload takes. The Python rule alone fixes the CLI path only.
- PIN-10 says the two validators agree on every shared case. The check stayed green because no case in `pipeline/jp/tests/fixtures/lean_cases.json` held a fixed-tail alternative in `keys`.
- The header of `lean_cases.json` says that when the Python rule changes, the Node port and the expectations change with it.

Rule: when a late fix changes a rule that has a twin in another language, put the twin, its test and the shared case file inside the fix's fence. Add one shared case with the exact expected warning, so both suites pin the same text.
Rule: a rule change that no shared case exercises passes the agree-check untested. Add the case in the same commit as the rule.

Open at land: whether `lean.js` was ported later is not known to this servitor. Also open: the Dart builder `_keyOf` blanks one key per example (the first that ends a phrase), while `warnings()` tests each key against every example that holds it, so a warning can name a key the builder never blanks there.

Related: [[a-lean-record-validator-must-refuse-whatever-the-builder-cannot-read-and-each-audit-round-found-another-gap]], [[hypothesis-a-kana-particle-key-matches-inside-a-longer-word-so-pattern-attach-and-span-merges-need-real-sheet-data]].

Grounding: rung 4. The refinery and late-fix worktrees were reaped, and the cwd checkout holds no `firebase/sheet_functions/`. Facts come from the pinned audit at edf7340 and the worker's late-fix notes. Verify before acting: Grep `pattern.keys` in `firebase/sheet_functions/lean.js` and `pipeline/jp/lean.py`.

> archived 2026-12-23: resolved — moved to archive
