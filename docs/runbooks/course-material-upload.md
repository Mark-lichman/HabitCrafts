# Upload your course material to your account

Plan 2026-11-30-learning-mastery-build, Task 19 (D4, End state 12, backstop 3).

The app loads the Japanese course from the signed-in account, not from the repo. The
course files sit in Storage under `users/<uid>/course/`. Their manifest is the Firestore
document `users/<uid>/jp_course/manifest`. Only the owner can read them. The phone keeps a
copy, so the course opens offline after the first load.

Run these steps once before Task 20 merges. Task 20 deletes the course from the repo, so
the copy in step 2 must exist first.

## What you need

- The Firebase project `tiny-habits-jf61nl`, bucket `tiny-habits-jf61nl.firebasestorage.app`.
- The Firebase CLI, signed in with `firebase login`.
- The Google Cloud CLI, for `gcloud auth application-default login`.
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
4. **Install the admin SDK in the pipeline venv.** Run
   `pipeline/.venv/Scripts/python -m pip install firebase-admin`. CI does not install it,
   because only the upload uses it.
5. **Sign in for the upload.** Run `gcloud auth application-default login` with the Google
   account that owns the Firebase project.
6. **Upload.** Run
   `pipeline/.venv/Scripts/python pipeline/jp/publish.py --upload <uid> --bucket tiny-habits-jf61nl.firebasestorage.app`.
   It republishes the course folder, then uploads it. To upload the folder as it stands,
   run `pipeline/.venv/Scripts/python pipeline/jp/course_upload.py <uid> --bucket tiny-habits-jf61nl.firebasestorage.app`.
   The upload prints how many files it sent. The first run sends every file. A later run
   sends only the files that changed.
7. **Check the account.** In the Firebase console, Storage shows
   `users/<uid>/course/jp_lessons.json`, `jp_grammar.json` and `img/` with every picture.
   Firestore shows `users/<uid>/jp_course/manifest` with `files`, `pictures` and
   `publishedAt`.
8. **Check the phone (backstop 3).** Install the build only after its CI is all green.
   - On mobile data, sign in and open Words. Note how long the first load takes.
   - Open a lesson with pictures and wait for them to show.
   - Turn on airplane mode, close the app fully, and open it again. Words, grammar and
     pictures still show.
   - If the first load is too slow on mobile data, say so before Task 20 merges.

## If something goes wrong

- **"name the Storage bucket"**: pass `--bucket` or set `JP_COURSE_BUCKET`.
- **"no jp_grammar.json" or "words name pictures that are not in img/"**: the course folder
  is incomplete. Copy the missing files from step 2, then upload again.
- **The app says the course is not on this device**: it has not loaded the course online
  yet. Connect once, sign in, and open Words.
- **Another account sees no course**: expected. Each account has its own course. Upload to
  that account's uid.
