# Deploying to Firebase

The project is **`tiny-habits-jf61nl`**, and it is the only one. There is no staging
target: everything here touches the database real accounts live in.

There is no `.firebaserc`, so **every command names the project explicitly**. That is
deliberate rather than an oversight — nothing should default to production.

```sh
cd firebase
```

Every command below runs from that directory.

## Before the first deploy

```sh
npm install -g firebase-tools
firebase login                       # opens a browser; needs a real OAuth round trip
firebase projects:list               # tiny-habits-jf61nl should appear
```

`firebase login` cannot be scripted or run from a non-interactive session. If you are
automating this, use a CI service account rather than a personal token.

## Rules

### You cannot lock yourself out with a typo

Firebase **compiles rules server-side and refuses to publish invalid ones**. A syntax
error gives you a failed deploy with a line number; it does not push broken rules. On
top of that, rules keep full version history in the console with one-click rollback.

What that does *not* catch is a rule that compiles and is semantically wrong — one that
locks out real users while parsing perfectly. That is what the verification step below
is for, and it is not optional.

### Diff the Storage rules against the console first

The repo holds no copy of the live Storage ruleset (see the note at the top of
`firebase/storage.rules`). The rules deploy replaces the live ruleset with the file, so a
live rule the file lacks is gone after it. Before every deploy that names `storage`,
diff `storage.rules` against the live ruleset:

1. Open the console: Storage → Rules. Copy the live text.
2. Save it as `storage.live.rules` outside every git checkout, such as `~/storage.live.rules`.
3. From `firebase/`, run `git diff --no-index ~/storage.live.rules storage.rules`.

Expect only the lines the repo changed on purpose: the `signedIn()` helper, the
`top != 'users'` condition on the shared read, and the `users/{userId}/` match that gives
each account its own folder. The shared read of the app
files (`cms_uploads/`, `gifs/`, `icons/`, `videos/`) must be in both. If the live text
holds a rule the file lacks, stop. Add the rule to the file, or write down why it goes,
before you deploy.

Study sheets need no Storage rule of their own. The app uploads a sheet under
`users/{uid}/sheets/{id}/`, and the owner-only `users/{userId}/` match already covers it.

### Deploy

Rules before functions, always. They are instant, reversible, and they are the half that
closes a data leak.

```sh
firebase deploy --only firestore:rules,storage --project tiny-habits-jf61nl
```

The Firestore rules carry the study sheet rules: the owner-only sheet material, its one
status change from `review` to `ready`, and the usage count under
`users/{uid}/jp_usage/`, which no client writes. Deploy them before `sheet_functions` and
before any build that turns on the in-app upload.

### Verify, from outside

The check that matters is whether an **unauthenticated** caller can still read. No login,
no API key, nothing:

```sh
curl -s "https://firestore.googleapis.com/v1/projects/tiny-habits-jf61nl/databases/(default)/documents/users?pageSize=1"
```

* **Leaking:** HTTP 200 and a `"documents"` array. On 2026-09-18 this returned real
  records including `email` and `display_name` to a caller with no credentials at all.
* **Fixed:** `PERMISSION_DENIED`.

If documents still come back, the rules did not take. Stop and check the console's Rules
tab before doing anything else.

Then open the app **signed in** and confirm Community, group member lists and profile
photos still load. Tightening a read rule breaks exactly those things when it is wrong,
and nothing else will tell you.

## Functions

### Name the codebase, or you deploy twice as much as you meant to

`firebase.json` declares the codebases listed in its `functions` array, and the
`custom_cloud_functions` codebase holds **nine** functions
(`grep -c "^exports." custom_cloud_functions/index.js`).
A codebase-wide deploy redeploys all nine with freshly
resolved dependencies, which is how an unrelated function breaks on a day you only meant
to touch one.

```sh
firebase deploy --only functions:custom_cloud_functions:deleteAllUserData --project tiny-habits-jf61nl
```

The `custom_cloud_functions:` in the middle is the codebase. Omit it and you deploy
every codebase in that array.

### The `sheet_functions` codebase

`sheet_functions` reads a learner's uploaded study sheet. `sheet_functions/index.js`
defines `extractSheet`, which runs when the app adds a `sheet` material. It also loads
`renderSheetVoices` from `voices.js` and `cropSheetPictures` from `pictures.js`, which run
when the learner taps Looks right, and the callable `sortSheetSkills` from `skills.js`,
which the goal offer calls when the learner links a sheet to goals. Each function adds to
the account's usage count in
`users/{uid}/jp_usage/{yyyy-mm}`
(`extractions`, `countChecks`, `voices`, `skillSorts`, `crops`), and only these functions write it. The
extraction trigger adds both `extractions` and, for its count check, `countChecks`. The
skill sort adds `skillSorts`, held to the monthly cap that
`firebase/sheet_functions/config.js` sets. It uses the same provider key as the
extraction.

It also loads the callable `rereadSheetPage` from `reread.js`, which reads one unread page
again from a new photo or file. Its count is one document per sheet,
`users/{uid}/jp_usage/sheet-{sheetId}`, and never the month's document. Its fields are
`retakesUsed`, `reservation`, `pages`, `unanswered` and `unansweredDay`. The header of
`reread.js` says what each one holds. It uses the same provider key too.

Deploy it after the rules above, in this order:

1. **Set the provider key once.** The extraction calls the model through OpenRouter. Its
   key lives only in Secret Manager, under the name that `PROVIDER_KEY_SECRET` holds in
   `firebase/sheet_functions/config.js`. Paste the key when the CLI asks:

   ```sh
   firebase functions:secrets:set OPENROUTER_API_KEY --project tiny-habits-jf61nl
   ```

2. **Check the voice key.** The voices use the same Azure key as `speech_functions`,
   the secret `AZURE_SPEECH_KEY`. A secret belongs to the project, so set it only if
   `firebase functions:secrets:get AZURE_SPEECH_KEY --project tiny-habits-jf61nl`
   finds none. The region is the plain param `AZURE_SPEECH_REGION`. At the first deploy
   the CLI asks for it: give the region `speech_functions` uses. The CLI saves it in
   `sheet_functions/.env.tiny-habits-jf61nl`, which git ignores.
3. **Install, then deploy.** The CLI loads `index.js` before the upload, so it needs the
   packages locally:

   ```sh
   npm install --prefix sheet_functions --no-audit --no-fund
   firebase deploy --only functions:sheet_functions --project tiny-habits-jf61nl
   ```

4. **Read the list back.** `firebase functions:list --project tiny-habits-jf61nl` shows
   `extractSheet`, `renderSheetVoices`, `cropSheetPictures`, `sortSheetSkills` and
   `rereadSheetPage`.

The deploy is safe while the in-app upload is off. A build with the upload off adds no
`sheet` material, so no extraction runs. `docs/runbooks/course-material-upload.md` says
when the upload turns on.

#### The model and the caps live in the config

`firebase/sheet_functions/config.js` names the extraction model (`EXTRACTOR_MODEL`), the
skill sort model (`SKILL_SORT_MODEL`), the provider, the key's secret name, the page cap
(`PAGE_CAP`), the monthly extraction cap per account (`MONTHLY_EXTRACTION_CAP`), the
largest page file (`MAX_PAGE_BYTES`), the free retakes per sheet (`RETAKES_PER_SHEET`), the
retake calls with no answer per sheet per day (`MAX_UNANSWERED_PER_DAY`), the monthly skill sort cap per account
(`MONTHLY_SKILL_SORT_CAP`) and the sort's item, character and goal limits
(`MAX_SORT_ITEMS`, `MAX_SORT_CHARS`, `MAX_SORT_GOALS`). Read the values there. This doc does not restate them, so they cannot go stale here. The voice
and picture limits sit beside their code: `MAX_VOICE_LINES` in `voices.js` and
`MAX_CROPS_PER_SHEET` in `pictures.js`.

To change a value, edit the file and redeploy `sheet_functions`. These changes reach
further:

* **`PAGE_CAP` or `MAX_PAGE_BYTES`.** The app checks an upload against the same values
  (`kSheetPageCap` and `kSheetMaxFileBytes` in `lib/quiet_room/sheets/sheet_upload.dart`).
  Change both, and ship a new app build.
* **`EXTRACTOR_MODEL`, `MAX_OUTPUT_TOKENS` or `prompt.md`.** A final eval report is bound
  to what it scored: the model, its output limit, `prompt.md`, the lean contract text, the
  keys (each `gold.json`) and the true boxes (each `true_boxes.json`). If one of them
  changes, `pipeline/jp/sheet_eval.py check` fails, and CI with it. No command of
  `sheet_eval.py` clears that failure. `run --final` refuses, because the final run runs
  once. `rescore` refuses, because the saved outputs do not count after the change. Only the
  value that the report scored passes. `bound_hashes` in `sheet_eval.py` holds the list. The first report
  (2026-12-20) is the one exception. It is bound to the model and the keys only, so it
  accepts a changed `prompt.md` while upload is off.
* **The function's timeout.** The app shows a sheet still extracting past
  `kExtractionTimeout` (in `sheet_upload.dart`) as failed. Keep it equal to
  `timeoutSeconds` in `index.js`. `RUN_BUDGET_MS` in `extract.js` must stay below it, and
  `extract.test.js` checks that. `rereadSheetPage` has its own timeout in `reread.js`.
  `REREAD_DEADLINE_MS` must stay below it and `RESERVATION_MS` above it, and
  `reread.test.js` checks both.

A learner past the monthly cap sees the cap line in the job view, and the material fails
with `failure: 'cap'`. The count resets with the calendar month (UTC). To read an account's
use, open `users/{uid}/jp_usage/` in the console.

### Two things that will look like errors and are not

* **Node version.** The functions declare Node 22; your machine may run another
  version. The runtime in Google Cloud is Node 22 regardless, so a local version warning is
  about your install, not the deployed function.
* **No `package-lock.json`.** `firebase-admin` is pinned as `^11.8.0` and resolves fresh
  at deploy, so two deploys a month apart can ship different minors. That is a real
  hazard worth fixing (S11), but it does not block a deploy.

## Proving account deletion actually deletes

**Do this on a throwaway account before trusting it with your own.**

The reason is specific. The previous version of `deleteAllUserData` reported success while
deleting nothing — `db` was never defined, the catch swallowed the error, and the app told
people their data was gone. It had never worked and could not have: the queries compared
`user` to a uid string while every `user` field in the schema is a DocumentReference.

A function that lies about deleting looks identical, from the app, to one that works. The
only way to tell them apart is to look in the database.

1. Sign up with a throwaway Google account.
2. Create a habit, check it in, set a reminder, upload a profile photo.
3. Delete the account from inside the app.
4. In the console, confirm **all** of:
   * `users/{uid}` is gone, and with it `users/{uid}/user_activity`
   * `habits`, `checkins`, `goals`, `reminders`, `user_group_search`,
     `chat_messages` hold nothing for that user
   * `group_member_state` holds nothing with that `member`
   * Storage `users/{uid}/` is empty
5. Read the Functions log. You want `Deleted data for <uid>: {...}` with real counts.

If anything survives, the function now **throws and the run shows as failed**. That is the
point of the rethrow: a deletion that did not happen must not look like one that did.

### What is deliberately left behind

Three collections are not touched, and each is a decision rather than an omission. They
are documented in `delete_all_user_data.js`:

| Collection | Why it stays |
|---|---|
| `groups` (`creator`) | Deleting a group removes it for every member. `deleteGroupsByCreator` exists for that and is a separate call. |
| `chats` | A thread has two sides; deleting it removes the other person's history. |
| `flags` | Moderation records. Both app stores expect the trail to outlive the reported party. |

If any of these should go, it needs its own ticket and its own argument.

## Do not deploy `cleanInvalidUserGroupEntries`

It has the same undefined `db` as the old deletion function, and **it must keep it**.

It is an `https.onRequest` endpoint with **no auth check**, inert today only because it
throws. Defining `db` switches on a publicly callable URL that bulk-deletes. Worse, it
passes a DocumentReference to `.doc()`, which expects a string, so `exists` is false for
every row — the first caller would wipe the entire `user_group_search` collection.

It needs deleting or securing. Not repairing.

## Retiring the old `goals` collection

The habit screens no longer read or write the top-level `goals` collection, and the rules
close it to every client (plan 2026-11-30, Task 18). The Japanese goals live in
`users/{uid}/jp_goals` and are not part of this.

The rules file deploys whole, so the `goals` rule cannot be held back. The first rules
deploy of this release also carries the `users/{uid}/jp_goals` rules it needs to save
goals, and that same deploy closes `goals`. From then on, an older build shows a spinner on
home and profile where its habits used to be. It also cannot create a habit, because its
Create Habit reads `goals` before the habit write.

Only the steps below wait for the release without `goals` to be on every device. Do them
in order:

1. Export the old documents first. Admin access skips the rules. The export goes to
   `gs://tiny-habits-jf61nl-admin-exports`, a bucket outside Firebase Storage. No Firebase
   client rule covers it, and only project IAM grants access. Do not export to the default
   `tiny-habits-jf61nl.appspot.com` bucket: `firebase/storage.rules` lets every signed-in
   user read it. Create the bucket once if it is missing:

   ```sh
   gcloud storage buckets create gs://tiny-habits-jf61nl-admin-exports \
     --uniform-bucket-level-access --project tiny-habits-jf61nl
   gcloud firestore export gs://tiny-habits-jf61nl-admin-exports/goals-$(date +%F) \
     --collection-ids=goals --project tiny-habits-jf61nl
   ```

2. Check that the export folder exists in that bucket and is not empty.
3. Delete the collection:

   ```sh
   firebase firestore:delete goals --recursive --project tiny-habits-jf61nl
   ```

4. Once the delete is confirmed and the export is no longer needed, delete the export:

   ```sh
   gcloud storage rm --recursive gs://tiny-habits-jf61nl-admin-exports/goals-<date>
   ```

`deleteAllUserData` still deletes a user's `goals` documents, so an account deleted before
step 3 leaves nothing behind there.

## Rollback

* **Rules:** console → Firestore → Rules → History → pick the previous version → Publish.
  Takes about ten seconds.
* **Function:** `git revert <sha>`, then redeploy that one function with the same
  `--only` target.

## What deploying does not fix

Rules and the deletion function close the data objections. They do not touch:

* the reminder scheduler's UTC day-of-week bug, which skips evening reminders across the
  Americas (`docs/testing/journeys.md` J11)
* the five journeys still marked BROKEN, and the seven still UNVERIFIED
* the absence of any test at all

`flutter analyze` reports zero errors, and CI passes on `--no-fatal-warnings` with ~4,100
warnings and infos underneath. Per S10, treat that green check as asserting that nothing
is a hard error, and nothing more.
