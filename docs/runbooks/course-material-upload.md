# Upload your course material to your account

Plan 2026-11-30-learning-mastery-build, Tasks 19 and 28 (D4, End state 12, backstops 3
and 6). Plan 2026-12-16-sheet-upload-and-extraction, Task 8 (the in-app upload).

There are two ways to get a study sheet into an account:

- **The main path: the learner adds the sheet in the app.** See "Add a sheet in the app"
  below. It needs no operator step for each sheet.
- **The fallback: the operator pipeline.** You publish a course folder and upload it to
  one account, as the rest of this runbook says. Use it while the in-app upload is off,
  for a whole course, or for a sheet the in-app upload cannot read.

## Add a sheet in the app

Plan 2026-12-16-sheet-upload-and-extraction (D3 to D8, D20). The learner picks a PDF or
pictures of the sheet's pages. The app uploads them under `users/<uid>/sheets/<id>/` and
adds the material `users/<uid>/jp_materials/<id>` with kind `sheet`. Adding the material
starts the `extractSheet` function, which writes the lean records to
`users/<uid>/sheets/<id>/lean.json`. The learner then reviews the items and the lesson cut,
fixes or removes items, and taps Looks right. Nothing from the sheet joins practice before
Looks right. After it, the app offers the learner's goals and stores the chosen links on
the sheet's material. The voices and the sheet's own pictures render then too, and cache
under the sheet.

### When it is on

These entries open the upload: "Add your study sheet" in onboarding, Add a sheet at the top
of Library > Lessons, and Add a sheet on a goal's Little tree. Each opens it only while
`kSheetUploadReady` in `lib/quiet_room/onboarding/material_step.dart` is true. While it is
false, each shows the next-update sheet and uploads nothing.

The switch follows the committed sheet eval. To read the eval's result, run
`pipeline/.venv/Scripts/python pipeline/jp/sheet_eval.py check pipeline/jp/tests/fixtures/sheets/eval_report.json`.
On a recorded miss it prints `MISS: upload stays off`, and the switch must stay false. A
later eval run that passes the bar turns the switch on, in its own change. Until then, the
operator pipeline below is the only path.

### Before the first in-app upload

1. Deploy the rules, then the `sheet_functions` codebase, as `docs/deploy.md` says under
   "Diff the Storage rules against the console first" and "The `sheet_functions`
   codebase". The Storage rules need no change for sheets.
2. If the web build will review sheets, run the step "Let the web app read the bucket" below
   once for the bucket. The review reads each sheet's `lean.json` from Storage, and a browser
   refuses that read until the setting exists. The setting covers the whole bucket, so one
   run serves the course and the sheets.
3. Install a build with the switch on, and only after its CI is all green.
4. Add one short sheet from a test account. The job view moves from reading to review.
   Tap Looks right, link the sheet to a goal, and the sheet's lessons show in that goal's
   Little tree and in Library > Lessons.

### Limits

`firebase/sheet_functions/config.js` sets the page cap, the monthly extraction cap per
account and the largest page file. Read the values there. The function reads no page past
the page cap, and the job view names the pages it read. Past the monthly cap,
the job view shows the cap line, and the learner waits for the next calendar month (UTC).
The skill sort has its own monthly cap in the same file. Past it, every item of a linked
sheet goes to the sheet skill, and no job fails.
An unread page can be read again from a new photo or file. The same file sets the free
retakes per sheet and the daily limit on retake calls with no answer. The server keeps that
count in `users/<uid>/jp_usage/sheet-<id>`, outside the monthly cap.
Each extraction, extraction count check, voice, picture crop and skill sort adds to the account's count in
`users/<uid>/jp_usage/<yyyy-mm>`, which only the server writes.

### If an in-app sheet fails

A failed sheet's material names why in its `failure` field, and its `failureDetail` field
names the specific cause when the function knows it. The job view offers Try again.

- **`cap`**: the account reached the monthly cap. Wait for the next month, or raise the
  cap in `firebase/sheet_functions/config.js` and redeploy (`docs/deploy.md`).
- **`no-pages`**: the upload holds no file of a type the function reads. Ask for a PDF or
  pictures. A page file that is too large or damaged does not fail the sheet: the review
  lists that page as unread.
- **`model`**: the model call failed or timed out. Read the `extractSheet` log in the
  Functions console. Check the `OPENROUTER_API_KEY` secret, then try again.
- **`no-prompt`**: the deploy left out `prompt.md`. Redeploy `sheet_functions`.
- **`malformed`, `invalid` or `empty`**: the model returned no usable lean records. Try
  again once. If it fails again, use the operator pipeline for this sheet.
- **The job stays on reading past the function timeout**: the run was killed. The job
  view shows it as failed and offers Try again.

## The operator pipeline (the fallback)

The app loads an account's own Japanese course from the signed-in account, not from the
repo. The course files sit in Storage under `users/<uid>/course/`. Their manifest is the
Firestore document `users/<uid>/jp_course/manifest`. Only the owner can read them. The phone
keeps a copy, so the course opens offline after the first load.

Task 20 has merged, so the course is no longer in the repo. The copy in step 2 is the one
you made then, and a later run starts from your two folders.

## What you need

- The Firebase project `tiny-habits-jf61nl`, bucket `tiny-habits-jf61nl.firebasestorage.app`.
- The Firebase CLI, signed in with `firebase login`.
- The Google Cloud CLI, for `gcloud auth application-default login` and for the bucket
  setting in the step "Let the web app read the bucket".
- Your account's uid: Firebase console, Authentication, the row for the Google account you
  study with.

## Steps

1. **Deploy the rules first.** From `firebase/`, compare `storage.rules` with the live
   ruleset in the console (see the note at the top of that file). Then run
   `firebase deploy --only firestore:rules,storage`. Until this deploy, any signed-in user
   could read files under `users/`.
2. **Copy the course out of the repo.** Make a folder outside every git checkout, such as
   `~/habitcrafts-course`. Copy `assets/lessons/jp_lessons.json`,
   `assets/lessons/jp_grammar.json` and the whole `assets/lessons/img/` folder into it.
   Keep the `img/` folder name. Back this folder up: after Task 20 it is the only copy
   outside your account.
3. **Name the folder for the pipeline.** Set `JP_COURSE_DIR` to that folder, for example
   `export JP_COURSE_DIR=~/habitcrafts-course` in Git Bash. `publish.py` and
   `vocab_clean.py` now read and write there, never in `assets/`.
   **Then copy the pipeline inputs out of the repo (Task 28).** Make a second folder outside
   every git checkout, such as `~/habitcrafts-course-input`, and set `JP_COURSE_INPUT_DIR`
   to it: `export JP_COURSE_INPUT_DIR=~/habitcrafts-course-input`. `publish.py` and
   `catalog.py` read every input there. From `pipeline/jp/`, copy into it:
   - each `fixtures/<source>/lesson_bundle.json` to `bundles/<source>/lesson_bundle.json`
     (keep the five source folder names);
   - the whole `drafts/` and `review/` folders, under the same names;
   - `corrections.json`, `particle_clozes.json`, `particle_english.json`,
     `particle_sentences.json` and `uses.json`, at the top of the folder;
   - `class_notes.json`, at the top of the folder too, when you have class notes. It is
     optional: without it the course publishes as before. With it, `publish.py` adds its
     grammar points to their lessons and writes its words into `jp_lessons.json`.

   `kanji_n5_n4.json`, `speech_spellings.json` and `tanos/` stay in the repo. Back this
   folder up too: after Task 20 it is the only copy. After a new extractor run,
   `pipeline/jp/refresh_fixtures.py` copies the reviewed bundles into `bundles/`.
   Then run `pipeline/.venv/Scripts/python pipeline/jp/publish.py` once. The catalog now
   names each file by its folder's variable, for example
   `JP_COURSE_INPUT_DIR/uses.json`, so the course's `jp_grammar.json` changes, and the
   Upload step sends it.
   **Check the course (backstop 6).** With both variables set, run
   `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests`. The tests marked
   `real_course` then check this course: its counts against `docs/japanese-lessons.md`, its
   published files, and the 頭が痛いんです sentence. Without `JP_COURSE_INPUT_DIR` they
   skip, and the rest run on the made-up set under `pipeline/jp/tests/fixtures/`.
4. **Install the admin SDK in the pipeline venv.** Run
   `pipeline/.venv/Scripts/python -m pip install firebase-admin`. CI does not install it,
   because only the upload uses it.
5. **Sign in for the upload.** Run `gcloud auth application-default login` with the Google
   account that owns the Firebase project.
6. **Let the web app read the bucket.** A browser refuses a Storage download from another
   origin until the bucket allows that origin. The phone needs no such setting.
   `firebase/storage-cors.json` lists the origins of the web app and allows `GET` only.
   If you serve the web app from another origin, add it to that file first. Then run
   `gcloud auth login` with the Google account that owns the Firebase project, and run
   `gcloud storage buckets update gs://tiny-habits-jf61nl.firebasestorage.app --cors-file=firebase/storage-cors.json`
   from the repo root. To read the setting back, run
   `gcloud storage buckets describe gs://tiny-habits-jf61nl.firebasestorage.app --format="default(cors_config)"`.
   The setting replaces any earlier one on the bucket, and the Storage rules still decide
   who can read each file. A local web run must use the localhost origin in the file:
   `flutter run -d chrome --web-port 5000`.
7. **Upload.** First name the Firebase project for the admin SDK:
   `export GOOGLE_CLOUD_PROJECT=tiny-habits-jf61nl` in Git Bash. Without it, the
   application-default login of the step "Sign in for the upload" names no project, and
   the upload can stop with no project found. Then run
   `pipeline/.venv/Scripts/python pipeline/jp/publish.py --upload <uid> --bucket tiny-habits-jf61nl.firebasestorage.app`.
   It republishes the course folder, then uploads it. To upload the folder as it stands,
   run `pipeline/.venv/Scripts/python pipeline/jp/course_upload.py <uid> --bucket tiny-habits-jf61nl.firebasestorage.app`.
   The upload prints how many files it sent. The first run sends every file. A later run
   sends only the files that changed.
8. **Check the account.** In the Firebase console, Storage shows
   `users/<uid>/course/jp_lessons.json`, `jp_grammar.json` and `img/` with every picture.
   If the course folder holds `jp_lessons_lean.json`, Storage shows it there too.
   Firestore shows `users/<uid>/jp_course/manifest` with `files`, `pictures` and
   `publishedAt`.
9. **Check the phone (backstop 3).** Install the build only after its CI is all green.
   - On mobile data, sign in and open Words. Note how long the first load takes.
   - Open a lesson with pictures and wait for them to show.
   - Turn on airplane mode, close the app fully, and open it again. Words, grammar and
     pictures still show.
   - If the first load is too slow on mobile data, report it.
10. **Check the web app.** Open the web build in a browser, sign in with the same account
    and open Words. The words show, and a lesson with pictures shows its pictures. The
    browser keeps no copy, so it loads the course again on every visit.

## Upload a sample sheet

Plan 2026-12-11-onboarding, Task 8 (D7). A sample is one of Mari's sheets, published as a
course folder that any signed-in learner can add in onboarding. It sits in Storage under
`samples/jp/<sampleId>/`, not under an account. `samples/jp/index.json` lists every sample
by `id`, `title` and `sheetCount`, and the onboarding material step reads that list.

**Mari's permission covers testing only.** Before any store release, Mark clears it with
Mari. If she says no, take her samples out of `samples/jp/` and their rows out of
`samples/jp/index.json` before the release.

1. **Make the sample's folder.** Use a folder outside every git checkout, one per sample,
   such as `~/habitcrafts-samples/verb-pairs`. It holds `jp_lessons.json`,
   `jp_grammar.json`, `img/` and, when it has one, `jp_lessons_lean.json`, the same shape
   as the course folder in step 2 above.
   The upload refuses a folder that lacks a course file or a picture a word names.
2. **Pick the sample id.** It names the Storage folder, so use lowercase letters, digits,
   `-` and `_` only, up to 64 characters, such as `verb-pairs`. An upload with an id already
   in the index replaces that sample's manifest and its row. It deletes no file, so delete
   a dropped file in the console. Give `--title` and `--sheets` again, because the row is
   written whole.
3. **Sign in and name the project.** Do the steps "Install the admin SDK", "Sign in for
   the upload" and `export GOOGLE_CLOUD_PROJECT=tiny-habits-jf61nl` as for a course.
4. **Upload.** Run
   `pipeline/.venv/Scripts/python pipeline/jp/course_upload.py --sample <sampleId> --title "<title>" --course-dir <folder> --bucket tiny-habits-jf61nl.firebasestorage.app`.
   Add `--sheets <n>` when the folder holds more than one sheet. The title is what a
   learner sees in the list. The upload sends the changed files, then
   `samples/jp/<sampleId>/manifest.json`, then the index.
5. **Check Storage.** The console shows `samples/jp/<sampleId>/` with both course files,
   `img/` and `manifest.json`, plus `jp_lessons_lean.json` if the folder holds it.
   `samples/jp/index.json` has a row with the id, title and
   sheet count.

The Storage rules already let any signed-in, non-anonymous user read `samples/`, and no
client can write it. No rules deploy is needed for a sample.

## If something goes wrong

- **"name the Storage bucket"**: pass `--bucket` or set `JP_COURSE_BUCKET`.
- **"samples/jp/index.json is not JSON" or "has a samples value that is not a list of
  rows"**: the index in Storage was edited by hand. The
  sample upload stops before it writes anything. Fix the file in the console, or delete
  it and upload each sample again.
- **"not a sample id"**: use lowercase letters, digits, `-` and `_` only.
- **"no jp_grammar.json" or "words name pictures that are not in img/"**: the course folder
  is incomplete. Copy the missing files from step 2, then upload again.
- **"jp_lessons_lean.json is not valid lean records", "is not JSON" or "is not a JSON
  object" on that file**: the lean file in the course folder is broken. The upload stops
  before any write. Fix the file, then upload again.
- **"jp_lessons_lean.json: warning: ... key ... is the fixed tail of every example"**: the
  upload goes on, but that pattern's fill-the-key blank falls on a phrase every example
  ends with, so it tests a fixed phrase, not the rule. The warning names the pattern's `key`
  or one alternative in its `keys`. Set the pattern's `key`, or the alternative in `keys`
  that the warning names, to the part the rule changes (or drop that alternative), such as
  the た form before ほうが いいです, then upload again.
- **`publish.py` stops with "No such file" for a bundle, a draft or a `.json` input**:
  `JP_COURSE_INPUT_DIR` is unset or the input folder is incomplete. Set it, and copy the
  missing files as the step "Name the folder for the pipeline" says.
- **The `real_course` tests skip**: `JP_COURSE_INPUT_DIR` is unset or names no folder.
  The skip reason names the value it saw.
- **The app says the course is not on this device**: it has not loaded the course online
  yet. Connect once, sign in, and open Words.
- **The web app shows no course while the phone works**: the bucket does not allow the
  web app's origin. The browser console shows a CORS error on a
  `firebasestorage.googleapis.com` request. Run the step
  "Let the web app read the bucket" again. Check that the origin in the address bar is
  in `firebase/storage-cors.json`.
- **Another account sees none of this course**: expected. Each account has its own course.
  An account with no course of its own sees the starter course or the sample it picked, or
  the prompt to pick one. Upload to that account's uid.
