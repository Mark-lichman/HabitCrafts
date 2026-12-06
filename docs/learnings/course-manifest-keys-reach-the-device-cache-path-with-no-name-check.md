---
name: course-manifest-keys-reach-the-device-cache-path-with-no-name-check
description: Phase 6 Task 30 added the manifest key check, and only the picture read path still skips a name check
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-5
  type: project
  keywords: [CourseManifest.fromJson, manifest key, path traversal, DirectoryCourseCache, course_cache_io, jp_course manifest, #297, key name check, course_source.dart, cache index, defense in depth]
  provenance: code-verified
  slug: course-manifest-keys-reach-the-device-cache-path-with-no-name-check
  phase: 6
  tags: [security, course-material, resolved-defect, cascading-impact]
  created: 2026-12-05
---

**Superseded in Phase 6 (same tier, code-verified).** Task 30 landed the key check this lesson said was missing. At the landed tip, `CourseManifest.fromJson` in `lib/quiet_room/course_source.dart` keeps a `files` key only when it is `kCourseLessonsFile` or `kCourseGrammarFile`. It keeps a picture key only when `CourseManifest.isPlainPictureName` accepts it (ends in `.webp`, no `/`, no `\`, no `..`). `test/course_cache_hardening_test.dart` covers it. Read the Phase 5 text below as history.

One residual remains, rated Nit by the security seat and left as a note. `AccountCourseSource.pictureBytes` still builds `img/$file` with no name check. Its only caller passes the last path segment of a catalog name, so no `/` survives. The catalog comes from the owner's own course file. Add `isPlainPictureName` there only if a second caller appears. Verify still present before acting: Grep `isPlainPictureName` in `lib/quiet_room/course_source.dart`.

Lesson for rulings: the Phase 5 ruling listed this item, no task owned it, and it shipped one phase later only because the plan gave it its own task (Task 30). An absorb list item needs a named owner task.

---

At the Phase 5 landed content, `CourseManifest.fromJson` in `lib/quiet_room/course_source.dart` keeps every String key of `files` and `pictures`.
`AccountCourseSource` fetches each `files` key and `img/<key>` for each picture. `DirectoryCourseCache._file` in `lib/quiet_room/course_cache_io.dart` builds `'${dir.path}/$path'` with no normalization.
A key such as `../x` or `.index.json` would write outside the account's cache folder or over the hash index.

Risk is low today. Firestore rules make the manifest `write: false` for clients, and only the admin SDK in `pipeline/jp/publish.py` writes it. This is defense in depth against a bad publish, not an open exploit.

The 2026-12-05 relaunch ruling listed a "manifest key name check" (#297) among the items Task 19 absorbs. Three seats re-raised it. No fix commit added it, and no test names a rejected key.
Cosmetic items from the same list (CI comment, account-delete comment, standards doc) rode the phase-close polish task. This behavior item did not. A ruling's absorb list needs an owner per item, and the sweep takes cosmetic items only.

Suggested fix, from the audit: in `CourseManifest.fromJson`, keep a `files` key only when it is `kCourseLessonsFile` or `kCourseGrammarFile`. Keep a picture key only when it matches a plain `*.webp` name with no `/`, `\` or `..`. Add a `test/lesson_catalog_test.dart` case with `../evil` and `img/../x` keys that downloads and writes neither.

Related: [[a-static-cached-future-that-reads-a-source-moved-off-the-bundle-keeps-one-failed-load-and-the-first-account]], [[a-shown-picture-and-the-background-prefetch-share-one-part-file-for-the-same-path]].

Grounding: Read at the `_refinery` worktree of this run (HEAD 3bf9852, the phase integration tip, which the landed merge 7c84b60 carries unchanged; rung 2 by branch, not by exact tip SHA). Verify still present before acting: Grep `_hashes` in `lib/quiet_room/course_source.dart`.
