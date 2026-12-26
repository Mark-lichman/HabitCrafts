---
name: a-slice-that-says-set-the-upload-flag-true-loses-to-a-recorded-eval-miss-so-keep-it-false-and-inject-the-switch
description: "The Task 3 slice said set kSheetUploadReady true, but the committed eval records a miss, so the flag stays false."
metadata:
  type: project
  keywords: [kSheetUploadReady, D20, D19, eval_report.json, sheet_eval.py check, bar miss, uploadReady parameter, authority conflict, plan slice, End state 12, End state 14, upload off]
  provenance: code-verified
  slug: a-slice-that-says-set-the-upload-flag-true-loses-to-a-recorded-eval-miss-so-keep-it-false-and-inject-the-switch
  phase: 2
  tags: [plan-mismatch, deviation, sheet-upload-and-extraction, adr-worthy]
  created: 2026-12-20
---

The dispatched slice for Task 3 said: set `kSheetUploadReady` to true. The plan body said true only on a recorded eval pass. Ratified rows D19 and D20 say upload ships only when the committed report meets the bar, and a miss lands with upload off.
The committed `pipeline/jp/tests/fixtures/sheets/eval_report.json` records `"bar": "miss"`. `sheet_eval.py check` fails a recorded miss while the flag is true (End state 14). End state 12 names the next-update sheet for a miss.

The worker kept the flag false. It gave onboarding's entry and Your tree's Add a sheet an injectable `uploadReady` parameter, and tested both outcomes. A test in `test/sheet_upload_test.dart` binds the flag to the report: `kSheetUploadReady is on only while the committed eval records a pass`.
Three auditors confirmed this as correct, not a defect. This is a deviation from the slice text, and it is ADR-worthy only if the operator wants the rule written down.

Rule: when a slice sentence conflicts with a ratified decision row and an End state, the ratified row wins. Record the conflict in the worker report, keep both flag states testable, and bind the flag to the eval report with a test.
The slice wording "both entries" meant the on and off outcomes of one entry, not two screens. The Your tree entry belonged to Task 4.
To turn upload on later: pass the eval bar first, then flip the flag, then read [[an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial]].

Verify still present before acting: Grep `const bool kSheetUploadReady` in `lib/quiet_room/onboarding/material_step.dart` (value false), the `uploadReady` parameter in the same file, `sheetUploadReady` in `lib/quiet_room/onboarding/onboarding_widget.dart`, and read `bar` in `pipeline/jp/tests/fixtures/sheets/eval_report.json`.
