---
name: a-nan-or-negative-provider-cost-turns-off-the-sheet-eval-spend-cap
description: "The eval spend ledger accepts a NaN or negative cost, and then its cap check fails open."
metadata:
  type: project
  keywords: [spend cap, spend ledger, usage.cost, NaN, isfinite, paid run, budget fails open, sheet_eval.py]
  provenance: code-verified
  slug: a-nan-or-negative-provider-cost-turns-off-the-sheet-eval-spend-cap
  phase: 1
  tags: [gotcha, pipeline, eval, money, sheet-upload-flow]
  created: 2027-01-02
---

Open at the phase 1 land of sheet-upload-flow.

`_ask` in `pipeline/jp/sheet_eval.py` takes `usage.cost` from the reply with only a type check.
`NaN`, a negative number and a bool all pass it.
`_Ledger.settle` adds the value to the spend and saves it.
`_need` tests `spent + held + estimate > cap`, and `admit` tests `spent < reported`.
Both are false for `NaN`, so every later call and run passes the 10 USD cap (PIN-20).
A negative cost lowers the recorded spend.
`_Ledger.__init__` also accepts a saved `NaN` or negative value.

The fix is to use the cost only if it is finite and at least 0, else use the estimate.
The ledger load must refuse a value that fails the same test.
The case needs a bad provider reply, so the audit rated it Minor.

Rule: a money or quota guard written as `if total > cap: refuse` fails open on `NaN`.
Check `math.isfinite` where the number enters.

Before a paid run, check that the ledger file holds a finite number.

Verify still present before acting: Grep `isfinite` and `usage.get("cost")` in `pipeline/jp/sheet_eval.py`.
