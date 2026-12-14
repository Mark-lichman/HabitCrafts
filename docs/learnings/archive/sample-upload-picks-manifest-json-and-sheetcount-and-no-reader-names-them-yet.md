---
name: sample-upload-picks-manifest-json-and-sheetcount-and-no-reader-names-them-yet
description: "The sample upload fixes file and field names the plan never named, and each later reader must match them."
metadata:
  type: project
  keywords: [sample upload, samples/jp, manifest.json, sheetCount, index.json, course_upload, storage contract, writer reader contract]
  provenance: code-verified
  slug: sample-upload-picks-manifest-json-and-sheetcount-and-no-reader-names-them-yet
  phase: 3
  tags: [onboarding, storage, contract]
  created: 2026-12-12
---

Task 8 built `upload_sample` in `pipeline/jp/course_upload.py`.
The plan names no sample file layout, so the task chose one.
- Each sample lives under `samples/jp/<sampleId>/`, and its manifest is `manifest.json` (`SAMPLE_MANIFEST`).
- `samples/jp/index.json` lists each sample as a row with `id`, `title` and `sheetCount`.
- The manifest keys `files`, `pictures` and `publishedAt` match what `CourseManifest.fromJson` reads in `lib/quiet_room/course_source.dart`.

No reader of `samples/jp` existed at the phase 3 landed tip.
Task 7 (the sample reader) and Task 15 must read these exact names.
A mismatch fails silently: the picker finds no samples or a count of zero.
So the phase-close audit should check the reader names against the writer.

Other facts from the same task:
- A re-upload with an existing id replaces that sample's manifest and its index row whole. It deletes no Storage file, and `sheetCount` resets if `--sheets` is left out. The runbook `docs/runbooks/course-material-upload.md` now says so.
- The upload checks the index shape (`samples` must be a list of rows) before its first write, so a hand-edited index stops it with `CourseRefused` and nothing is half uploaded.

Locate-cue: verify still present before acting. Found at `pipeline/jp/course_upload.py` (`SAMPLE_INDEX`, `SAMPLE_MANIFEST`, `upload_sample`) @ phase 3.
Related: [[a-web-build-that-downloads-course-files-with-getdata-needs-a-cors-config-on-the-storage-bucket]], [[course-manifest-keys-reach-the-device-cache-path-with-no-name-check]].

> archived 2026-12-14: resolved — moved to archive
