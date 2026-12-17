---
name: a-session-that-moves-its-index-past-the-end-then-awaits-a-store-write-builds-a-null-try-unless-build-has-a-wait-arm
description: "A widget that sets its index past the last item and then awaits a write needs a build arm for a null current item."
metadata:
  type: project
  keywords: [null check, current is null, index past end, await in setState gap, lesson_done, markLessonDone, in-memory store microtask, first run finish, lesson-finishing, frame during await]
  provenance: code-verified
  slug: a-session-that-moves-its-index-past-the-end-then-awaits-a-store-write-builds-a-null-try-unless-build-has-a-wait-arm
  phase: 2
  tags: [gotcha, test-fixture, lessons-and-learning-tree]
  created: 2026-12-17
---

Three audit seats found one Major in Task 8, the lesson session. The fix landed in the same task.

`_next` in `lib/quiet_room/lessons/lesson_session_widget.dart` set `_index` to `_run.length` in `setState`. It then awaited `_finish`. A first run awaits `store.markLessonDone` inside `_finish` before it sets `_done`.

A frame built in that gap reached `_tryView(t, _current!)`. `_current` was null, so the null check threw on the last answer of every first run.

The 32 tests could not see it. `JpStoreMemory` completes a write through microtasks, and `flutter_test` flushes microtasks before it builds a frame. The sqlite and web stores do real I/O, so a frame can build first.

A repeat run was safe because it has no await before it sets `_done`.

Fix at the tip: `build` reads `_current` once into a local. A null current item with `_done` false shows a spinner keyed `lesson-finishing`.

Rule: if a handler moves an index past the end and then awaits, `build` needs an arm for the null item. The test must hold the write on a `Completer`, pump one frame, and assert `tester.takeException()` is null.

Verify still present before acting: Grep `lesson-finishing` in `lib/quiet_room/lessons/lesson_session_widget.dart` (found at phase 2, landed tip 5933caa).

Related: [[a-slow-moments-load-can-finish-after-a-second-end-card-and-overwrite-it-because-finish-guards-only-the-phase]].
