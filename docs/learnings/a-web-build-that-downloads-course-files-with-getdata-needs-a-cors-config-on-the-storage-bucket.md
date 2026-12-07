---
name: a-web-build-that-downloads-course-files-with-getdata-needs-a-cors-config-on-the-storage-bucket
description: The web build cannot read the course until the bucket has a CORS config, and applying it is an operator step
metadata:
  type: project
  keywords: [CORS, Firebase Storage, Reference.getData, web build, course download, gcloud storage buckets update, storage-cors.json, runbook, course-material-upload, CourseUnavailable, bucket]
  provenance: code-verified
  slug: a-web-build-that-downloads-course-files-with-getdata-needs-a-cors-config-on-the-storage-bucket
  phase: 5
  tags: [storage, web, runbook, course-material]
  created: 2026-12-05
---

`FirebaseCourseRemote.download` in `lib/quiet_room/course_source_firebase.dart` reads each course file and picture with `Reference.getData`. On Flutter web that is a browser fetch, and Storage refuses it unless the bucket allows the page origin. The phone needs no setting.

Three audit seats raised the missing step as Major. The relaunched Task 19 worker's first pass skipped it, although the 2026-12-05 hold ruling ordered it. A fix round landed it.
State at the landed content: `docs/runbooks/course-material-upload.md` has a step "Let the web app read the bucket". It runs `gcloud storage buckets update gs://<bucket> --cors-file=firebase/storage-cors.json` before the upload. A web check (step 10) and a troubleshooting entry name the browser CORS error.
`firebase/storage-cors.json` lists the Hosting origins and `http://localhost:5000` and allows `GET` only. `test/course_runbook_test.dart` pins the step order, the command and the origins.

Not checked: the live bucket. The runbook step is for Mark to run. Until he does, the web build shows `CourseUnavailable` on the first course load even after a good upload.
Check the live setting with `gcloud storage buckets describe gs://<bucket> --format="default(cors_config)"` before calling the web target done.
A new web origin needs a line in `firebase/storage-cors.json` and a rerun, because the setting replaces the earlier one.

Rule: a plan that moves a web-read asset into Storage must put the bucket CORS step in the same task as the code. A worker report that lists only a comment edit while the ruling names the step is a miss.

Related: [[web-deploy-ships-hosting-only-so-push-sender-changes-need-a-manual-functions-deploy]].

Grounding: Read at the `_refinery` worktree of this run (HEAD 3bf9852, the phase integration tip carried unchanged by landed merge 7c84b60; rung 2 by branch). Verify still present before acting: Read `firebase/storage-cors.json`.
