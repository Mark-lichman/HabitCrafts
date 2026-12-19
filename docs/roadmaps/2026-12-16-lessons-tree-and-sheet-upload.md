# Lessons, the learning tree and sheet upload — 2 plans

| # | Plan | Files owned | Ver | Depends on |
|---|------|-------------|-----|------------|
| 1 | [lessons-and-learning-tree](../plans/2026-12-16-lessons-and-learning-tree.md) | `lib/quiet_room/lessons/`, `lib/quiet_room/tree/`, the fold's sources, home, Library, `pipeline/jp/lean.py`, the OPM and pathways docs | next free patch | — |
| 2 | [sheet-upload-and-extraction](../plans/2026-12-16-sheet-upload-and-extraction.md) | `firebase/sheet_functions/`, `lib/quiet_room/sheets/`, usage rules, the CI function steps | the patch after plan 1 | 1 |

## Dependency spine (strict landing order)

1 → 2

## Shared-file contention

| File | Plans | Risk |
|------|-------|------|
| `lib/quiet_room/tree/your_tree_widget.dart` | 1 (creates), 2 (adds the upload link) | low: plan 1 lands first |
| `docs/japanese-lessons.md` | 1, 2 | low: release notes only |
| `pubspec.yaml` | 1, 2 | low: each bumps in its own trailing phase |
| `pipeline/jp/lean.py` | 1 (creates), 2 (ports its rules to Node) | medium: a later rule change must update `lean_cases.json`, which both suites read |
| `lib/quiet_room/tree/learning_tree.dart` | 1 (creates), 2 (reads goal links) | low: plan 1 lands first |
| `lib/quiet_room/course_source_firebase.dart` | 1 (may read the lean file), 2 (reads ready sheets) | low: plan 1 lands first |
