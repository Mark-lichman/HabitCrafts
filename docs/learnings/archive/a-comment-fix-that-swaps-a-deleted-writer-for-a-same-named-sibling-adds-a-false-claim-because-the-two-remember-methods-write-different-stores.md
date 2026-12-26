---
name: a-comment-fix-that-swaps-a-deleted-writer-for-a-same-named-sibling-adds-a-false-claim-because-the-two-remember-methods-write-different-stores
description: "The polish task swapped the deleted lesson path for the word-card screen as a last_lesson writer, and that screen writes a different store."
metadata:
  type: project
  keywords: [comment lag, deleted writer, replacement name, last_lesson, jp.vocab.lastLesson, rememberLastGrammarLesson, word-card screen, grammar screen, seed_confirm_widget, polish task, false claim, same method name, sweep]
  provenance: code-verified
  slug: a-comment-fix-that-swaps-a-deleted-writer-for-a-same-named-sibling-adds-a-false-claim-because-the-two-remember-methods-write-different-stores
  phase: 6
  tags: [comments, sweep, cascading-impact, navigation-and-journeys]
  created: 2026-12-24
---

Recurrence of [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]] and [[a-five-phrase-sweep-for-lesson-meaning-missed-previous-lesson-next-lesson-finished-lessons-and-a-journeys-heading]].

Task 6 deleted the numbered lesson path. A comment in `lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart` said the grammar screen and the lesson path write `last_lesson` events. The polish task (`p6-polish`) changed "the lesson path" to "the word-card screen". Three audit seats named this as a Minor behavior finding.

The new claim is false. Only the grammar screen writes `last_lesson` events: `rememberLastGrammarLesson` has one caller, `_remember` in `lib/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart`. The word-card screen (`lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`) has its own `_remember`. That one writes the `SharedPreferences` key `jp.vocab.lastLesson`, which is a different store. The two methods share a name and nothing else.

The terminal pass of the polish task approved with no finding, and the comment is still wrong at the landed tip. The fix is to drop "and the word-card screen" from the comment.

Rules:
- When a comment lists the writers or readers of a fact, and one of them is deleted, delete it from the list. Do not name a substitute from memory.
- Grep the verb and the key (`last_lesson`, the key string, the helper name) to find the real callers, then name only those.
- A commit message that says "both screens call `_remember`" proves nothing about what each one writes.

Other findings of the same polish task were fixed before land. The `lesson_catalog.dart` course comment now says "from the words file header". The `_remember` doc in the grammar screen now opens with a subject. `test/item_path_marks_test.dart` no longer names the lesson page. These are recorded as a pattern, not as live instances. One straggler stays at the tip: `test/lesson_catalog_test.dart` line 238 still has the title "the lesson page fields". The assertions are fine, only the title lags.

Grounding: Read of lines 52 to 55 of `seed_confirm_widget.dart` at the `_refinery` worktree of this run (HEAD equals landed tip 3657279, rung 2) shows the false claim. Grep `jp.vocab.lastLesson` in `lib` finds only the word-card screen. Verify still present before acting: repeat those reads.

> archived 2026-12-26: resolved — moved to archive
