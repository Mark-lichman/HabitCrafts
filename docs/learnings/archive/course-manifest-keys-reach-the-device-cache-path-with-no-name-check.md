---
name: course-manifest-keys-reach-the-device-cache-path-with-no-name-check
description: "Resolved in two phases, one name check now covers account and sample manifests and the picture read path."
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-6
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

Resolved in onboarding phase 3, Task 20 (#418, code-verified at the landed content). A sample course manifest also carries picture names that become `img/<name>` cache paths, and the Task 7 audit rated that a Nit (only the admin SDK writes `samples/jp/`). The operator ruled one name check for sample and account manifests, routed to Task 20.
- `isCourseFileName` in `lib/quiet_room/course_source.dart` is the one check. `CourseManifest.fromJson` uses it for both the account manifest and the sample `manifest.json` (`_hashes` reports and skips a refused key).
- The picture read path now uses it too: a refused name is reported and throws. The residual above is closed.
- `_loadMaterials` skips a refused sample picture key with the same check. `test/course_file_name_test.dart` covers it.
- New residual, Nit, left as a note: each `fromJson` parse calls `_reportRefusedName` once per refused key, with no cap. The account manifest watch parses on every snapshot, so a manifest with many bad keys sends many non-fatal crash reports. Only the account owner or the sample publisher writes it.
- When a task reads a new manifest into the device cache, reuse `isCourseFileName` and `CourseManifest.isPlainPictureName`. Do not add a second copy of the check.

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

> archived 2026-12-23: resolved — moved to archive
