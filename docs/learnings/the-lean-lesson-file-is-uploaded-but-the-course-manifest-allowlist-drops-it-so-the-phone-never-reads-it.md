---
name: the-lean-lesson-file-is-uploaded-but-the-course-manifest-allowlist-drops-it-so-the-phone-never-reads-it
description: "course_upload.py sends jp_lessons_lean.json, but CourseManifest.fromJson keeps only two file names, so the lean branch is dormant on a device."
metadata:
  type: project
  keywords: [jp_lessons_lean.json, kCourseLeanFile, CourseManifest.fromJson, allowlist, loadLessonSheets, course_upload.py, AccountCourseSource, dormant path, plan 2, lean records]
  provenance: agent-unverified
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

Grounding: landed tip not readable (cwd was on branch exp/extraction-lab, refinery worktree reaped). Facts come from audit findings pinned at 890b7bc and ae52421 in the phase 1 log. Verify before acting: Grep `kCourseLeanFile` in `lib/quiet_room/course_source.dart`.
