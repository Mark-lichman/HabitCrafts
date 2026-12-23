---
name: the-first-held-out-sheet-eval-missed-at-68-percent-marked-cells-and-the-gap-looks-like-the-extractor-reading-label-columns
description: "Hypothesis, the held-out eval missed the 0.90 bar at 0.68 on marked cells because the extractor misread labelCols, not because of the scorer."
metadata:
  type: project
  keywords: [sheet_eval.py, eval_report.json, held-out, marked cells, labelCols, D19, D20, kSheetUploadReady, upload off, bar miss, gold.json, tutor-02, gram-03, judgeWrong]
  provenance: agent-unverified
  slug: the-first-held-out-sheet-eval-missed-at-68-percent-marked-cells-and-the-gap-looks-like-the-extractor-reading-label-columns
  phase: 1
  tags: [hypothesis, eval, extraction, sheet-upload-and-extraction]
  created: 2026-12-19
---

Task 16 ran the final eval once over 12 sheets. The committed report `pipeline/jp/tests/fixtures/sheets/eval_report.json` records `bar: miss`. Held-out marked cells scored 0.68 (17 of 25) against a 0.90 bar.
Under ruling D20 a miss lands phase 1 with upload off. `sheet_eval.py check` prints `MISS: upload stays off` and exits 0 only while `kSheetUploadReady` in `lib/quiet_room/onboarding/material_step.dart` is false. Plan 1 End states 12, 14 and 16 depend on that flag.

Hypothesis, two readings of the two misses (not run):
- The worker called both misses scorer artifacts.
- One audit seat read the tutor-02 key: the key has `labelCols` 2 and the recorded extraction has `labelCols` 1 with the same mark at [7,2]. The scorer shifts mark coordinates by each side's own label rows and columns, so a wrong `labelCols` is a real extraction error.
- Only the gram-03 miss (one table where the key has two) looks like a table-pairing difference.

Rule for the next run that tries to turn upload on: tune the prompt on `labelCols`, not the scorer. Loosening the scorer after reading held-out results tunes on the held-out set, which D19 forbids.
Rule: the judge denominator must not shrink. At the audit pin a judge reply with fewer verdicts than lines dropped records from `judgeWrong`. Check that a short or unparsable judge reply raises, so a partial judge never reaches the report.
Also open: if one sheet raises, the whole `pool.map` run stops and its spend is lost.

Grounding: rung 4. The cwd checkout (branch exp/extraction-lab) holds no `eval_report.json` at the landed tip. Facts come from the pinned audit at 3e111e8 and the gate-audit attestation at 7896f3a. Verify before acting: read `perSheet` in `eval_report.json` and the `labelCols` fields of the tutor-02 key and recording.
