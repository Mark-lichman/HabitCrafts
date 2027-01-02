---
name: run-final-does-not-refuse-while-the-first-eval-report-is-committed
description: "The deploy doc says run --final refuses, but today it makes the one paid final run."
metadata:
  type: project
  keywords: [run --final, confirm-paid-run, final eval run, PIN-8, covers_deciding, eval_report.json, deploy.md, paid run once]
  provenance: code-verified
  slug: run-final-does-not-refuse-while-the-first-eval-report-is-committed
  phase: 1
  tags: [gotcha, pipeline, eval, docs, sheet-upload-flow]
  created: 2027-01-02
---

State at the phase 1 land of sheet-upload-flow. It ends when a final report replaces the first one.

The eval bullet in `docs/deploy.md` says `run --final` refuses after a bound value changes.
`sheet_eval.py` refuses only if the committed report covers the deciding sheets.
The committed `pipeline/jp/tests/fixtures/sheets/eval_report.json` is the first report and has no `deciding` group.
So `run --final --confirm-paid-run` does not refuse today.
It makes the one paid final run on the hidden sheets.
Do not run it to see the refusal.

The same bullet first said `check` fails "until a new final eval run scores them".
The tool refuses that second run, so the remedy did not exist.

Rule: before a doc names a command as a remedy or says it refuses, read the guard's condition.
Check that condition against the state the repo is in now.
The doc tests in `pipeline/jp/tests/test_sheet_eval.py` pin phrases of this bullet.

Verify still present before acting: Grep `args.final and covers_deciding` in `pipeline/jp/sheet_eval.py` and `"deciding"` in the report file.
