# Lessons, the learning tree and sheet upload — 3 plans

| # | Plan | Files owned | Ver | Depends on |
|---|------|-------------|-----|------------|
| 1 | [lessons-and-learning-tree](../plans/2026-12-16-lessons-and-learning-tree.md) | `lib/quiet_room/lessons/`, `lib/quiet_room/tree/`, the fold's sources, home, Library, `pipeline/jp/lean.py`, the OPM and pathways docs | next free patch | — |
| 2 | [sheet-upload-and-extraction](../plans/2026-12-16-sheet-upload-and-extraction.md) | `firebase/sheet_functions/`, `lib/quiet_room/sheets/`, usage rules, the CI function steps | the patch after plan 1 | 1 |
| 3 | [navigation-and-journeys](../plans/2026-12-19-navigation-and-journeys.md) (draft) | Library chips, the lesson page, the Japanese home route, Discuss entry points, the one-screen start and the "i" notes | the patch after plan 2 | 2 |
| 4 | base-kana-and-kanji-lessons (placeholder, not yet authored) | base lessons that study sheets never carry, and the kanji lessons | the patch after plan 3 | 3 |

## Dependency spine (strict landing order)

1 → 2 → 3 → 4

## Shared-file contention

| File | Plans | Risk |
|------|-------|------|
| `lib/quiet_room/tree/your_tree_widget.dart` | 1 (creates), 2 (adds the upload link) | low: plan 1 lands first |
| `docs/japanese-lessons.md` | 1, 2 | low: release notes only |
| `pubspec.yaml` | 1, 2 | low: each bumps in its own trailing phase |
| `pipeline/jp/lean.py` | 1 (creates), 2 (ports its rules to Node) | medium: a later rule change must update `lean_cases.json`, which both suites read |
| `lib/quiet_room/tree/learning_tree.dart` | 1 (creates), 2 (reads goal links) | low: plan 1 lands first |
| `lib/quiet_room/course_source_firebase.dart` | 1 (may read the lean file), 2 (reads ready sheets) | low: plan 1 lands first |
| `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart` | 2 (removes Week rows), 3 (rebuilds the chips) | low: plan 2 lands first |
| `lib/components/pages/quiet_room_mastery/tonight_card.dart` | 2 (Home board), 3 (Discuss count) | low: plan 2 lands first |
| `lib/quiet_room/tree/your_tree_widget.dart` | 3 (where a pill leads) | low: plans 1 and 2 land first |

## Revisions of 2026-12-19

- **The tree, not the flower.** Plan 2 Phase 5 (Tasks 11, 13, 14) builds it, because those tasks already redraw the same screens (plan 2, D21).
- **Navigation, onboarding and in-place help.** Plan 3, after plan 2. Its prototype gate is built: canvas page "Navigation and journeys" and the local prototype at habitcrafts-prototype `3dfeff4`. Mark ruled OD1 to OD11 on 2026-12-19.
- `lib/quiet_room/lessons/lesson_end_widget.dart` joins plan 2 Task 11 for the stage names. Plan 3 does not touch it.

## Plan 4 placeholder: base kana and kanji lessons (Mark, 2026-12-23)

Study sheets carry a class's words, sentences and grammar. They never teach the base scripts, so the app supplies them itself.

- **Base kana lessons.** Hiragana and katakana, built on the starter course that `pipeline/jp/starter_kana.py` writes (onboarding plan, Task 6).
- **Base kanji lessons.** Kanji from `pipeline/jp/kanji_n5_n4.json`, the only list a kanji version may use.
- **Keep the kanji lessons.** No plan retires the existing kanji lessons and items. Plan 3 removes the numbered lesson screens, not kanji content.
- **Order.** Plan 4 if nothing claims that slot first, otherwise plan 5. Update the tree terms in the target design before this plan is authored.
