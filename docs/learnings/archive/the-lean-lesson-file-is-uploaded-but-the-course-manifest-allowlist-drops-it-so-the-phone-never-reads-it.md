---
name: the-lean-lesson-file-is-uploaded-but-the-course-manifest-allowlist-drops-it-so-the-phone-never-reads-it
description: "Resolved in phase 2, Task 19 lets the course source cache and serve jp_lessons_lean.json, and drops a stale lean record."
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-1
  type: project
  keywords: [jp_lessons_lean.json, kCourseLeanFile, CourseManifest.fromJson, allowlist, loadLessonSheets, course_upload.py, AccountCourseSource, dormant path, plan 2, lean records]
  provenance: code-verified
  slug: the-lean-lesson-file-is-uploaded-but-the-course-manifest-allowlist-drops-it-so-the-phone-never-reads-it
  phase: 1
  tags: [plan-mismatch, course-material, cascading-impact, lessons-and-learning-tree]
  created: 2026-12-17
---

Phase 1 made the pipeline upload an optional `jp_lessons_lean.json` (`pipeline/jp/course_upload.py`, `OPTIONAL_FILES`). It made `loadLessonSheets` in `lib/quiet_room/lessons/lesson_builder.dart` read that file first and fall back to the course files.

The device side never fetches it. `CourseManifest.fromJson` in `lib/quiet_room/course_source.dart` keeps a `files` key only for `kCourseLessonsFile` and `kCourseGrammarFile`. The sync loop downloads only those keys. So `readFile` for the lean name throws `CourseUnavailable`, and the catch-all falls back to the course files.

Effect: the role-play, pick-cell and lean fill-the-key tries are reachable only through a test `readFile`. Lesson cuts on a phone come from the course files until the manifest filter widens.

The allowlist is a deliberate security check ([[course-manifest-keys-reach-the-device-cache-path-with-no-name-check]]). Widen it by adding the one constant, and reuse the same name check. Do not drop the check.

No plan 1 task owns `course_source.dart`. The audit rated it Minor and asked the operator whether plan 1 or plan 2 widens it. The worker's wording in docs and in a `pipeline/jp/common.py` comment ("the app loads") reads ahead of the code until then.

Rule: a task that adds a new uploaded file must name the task that lets the device cache serve it. Until then, docs say the app reads it "once the course source keeps it".

Resolved in phase 2 (Task 19, landed tip 5933caa). `lib/quiet_room/course_source.dart` now names `kCourseLeanFile` in its file list, and `readFile` throws `CourseUnavailable` for a course with no lean file. When a manifest drops the lean file, `_load` removes the cached lean record from the index. The offline-start branch (`holdsFilesOf`) also requires that lean presence matches the manifest, so a stale lean copy is not served. Verify still present before acting: Grep `kCourseLeanFile` in that file. The diff to `holdsFilesOf` came from an audit Minor that was absorbed.

Pattern that stays: a cache that serves an optional file must handle the manifest dropping it on every path, including the offline-start one, not only the download path.

Original phase 1 grounding: landed tip not readable (cwd was on branch exp/extraction-lab, refinery worktree reaped). Facts come from audit findings pinned at 890b7bc and ae52421 in the phase 1 log. Verify before acting: Grep `kCourseLeanFile` in `lib/quiet_room/course_source.dart`.

> archived 2026-12-23: resolved — moved to archive
