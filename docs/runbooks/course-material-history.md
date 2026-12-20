# Remove the course material from the repo history

Plan 2026-11-30-learning-mastery-build, Task 21 (D4, End state 20, backstop 5).

Task 20 removed the course material from the tree. Every older commit still holds it, so
any clone still carries the course. This runbook rewrites the history of every branch so
that no commit holds a D4 path. It then replaces every pull request and every local
checkout, because each one still holds the old commits.

The rewrite changes the id of every commit. Run it once, by hand, after the WAR run lands
its last phase. No WAR run may be active while you run it.

`test/course_history_runbook_test.dart` pins the paths and the step order of this file.

## What it removes

The D4 paths, the same list as End state 12 and End state 20:

- `assets/lessons/`
- `pipeline/jp/drafts/`
- `pipeline/jp/review/`
- `pipeline/jp/fixtures/*/lesson_bundle.json`
- `pipeline/jp/corrections.json`
- `pipeline/jp/particle_sentences.json`
- `pipeline/jp/particle_clozes.json`
- `pipeline/jp/particle_english.json`
- `pipeline/jp/uses.json`

The public JLPT lists stay: `pipeline/jp/kanji_n5_n4.json` and `pipeline/jp/tanos/`.

## What you need

- Push access to `https://github.com/Mark-lichman/HabitCrafts.git`, and the `gh` CLI
  signed in as the owner.
- Python 3, for `git filter-repo`.
- The course folders of `docs/runbooks/course-material-upload.md` (step 2 and step 3
  there), backed up. After the rewrite they and your account are the only copies.

## Steps

1. **Wait for the last phase.** The WAR run must have landed its last phase on `main`.
   In the main checkout, run `git worktree list`. Every task worktree under
   `.claude/worktrees/` must be finished. Write the list down: you rebuild it later.
2. **Push all work you want to keep.** In every checkout, run `git status --short --ignored`
   and `git branch -vv`. Push every branch with commits that are not on GitHub yet. A commit
   pushed after the rewrite brings the old history back. Copy any untracked file you want
   to keep to a folder outside every checkout, but never a course file. Step 9 deletes the
   old checkout, so also copy out the ignored files you need: env files (`.env`, `.env.*`),
   keystores (`*.jks`, `*.keystore`, `*.pem`, `*.p12`), `android/key.properties`,
   service-account JSON (`serviceAccount*.json`) and `scratchpad/`.
3. **Back up the repo.** Run
   `git clone --mirror https://github.com/Mark-lichman/HabitCrafts.git ~/habitcrafts-backup-before-rewrite.git`.
   This copy holds the course in its history. Keep it outside every checkout and never
   push from it, except to undo the rewrite (see "If something goes wrong").
4. **Install filter-repo.** Run `python -m pip install git-filter-repo`. Then
   `git filter-repo --version` prints a version.
5. **Rewrite a fresh copy.** `git filter-repo` refuses to run in a clone that has local
   work, so make a new one:
   `git clone --mirror https://github.com/Mark-lichman/HabitCrafts.git ~/habitcrafts-rewrite.git`,
   then `cd ~/habitcrafts-rewrite.git`. Then run:

   `git filter-repo --invert-paths --path assets/lessons --path pipeline/jp/drafts --path pipeline/jp/review --path-glob 'pipeline/jp/fixtures/*/lesson_bundle.json' --path pipeline/jp/corrections.json --path pipeline/jp/particle_sentences.json --path pipeline/jp/particle_clozes.json --path pipeline/jp/particle_english.json --path pipeline/jp/uses.json`

   `--invert-paths` keeps everything except the listed paths. A `--path` that names a
   folder removes everything under it.
6. **Check the rewrite before you push.** In `~/habitcrafts-rewrite.git`, run the check
   of step 10. It must print `0`. Then run
   `git ls-tree -r --name-only main -- pipeline/jp/kanji_n5_n4.json pipeline/jp/tanos | wc -l`.
   It must print more than `0`, because the public lists stay.
7. **Force-push every branch.** `git filter-repo` removes the `origin` remote, so add it
   back: `git remote add origin https://github.com/Mark-lichman/HabitCrafts.git`. Then
   run `git push --force --all origin` and `git push --force --tags origin`. If GitHub
   refuses the push to `main`, allow force pushes in the branch rule (Settings, Branches)
   for this push only, then turn it off again. The push to `main` starts CI and the
   Android build, and a green CI run starts Deploy web. The tree is unchanged, so the
   deploy is harmless.
8. **Replace the open pull requests.** Run `gh pr list --state open`. A pull request
   keeps its old commits on GitHub, so close each one with `gh pr close <number>`. Then
   open it again from its rewritten branch with `gh pr create`. A draft pull request
   stays a draft: add `--draft`.
9. **Re-clone every checkout.** Every old checkout and worktree still holds the old
   commits, and a push from it brings them back, so re-clone each one. Rename the main checkout, for example
   `c:/Projects/hc-build` to `c:/Projects/hc-build-old`. Run
   `git clone https://github.com/Mark-lichman/HabitCrafts.git c:/Projects/hc-build`.
   In the new clone, run `/c/src/flutter/bin/flutter pub get`,
   `python -m venv pipeline/.venv` and
   `pipeline/.venv/Scripts/python -m pip install -r pipeline/jp/requirements-test.txt`.
   For the rules tests, run `npm ci --prefix firebase/rules-tests`,
   `npm install --prefix firebase/custom_cloud_functions --ignore-scripts`,
   `npm install --prefix firebase/functions --ignore-scripts`,
   `npm install --prefix firebase/speech_functions --ignore-scripts` and
   `npm install --prefix firebase/sheet_functions --ignore-scripts`.
   The Functions emulator loads every codebase in the `functions` array of
   `firebase/firebase.json`, so each one needs its packages.
   Add back the worktrees of step 1 that you still need, with `git worktree add`. Copy
   back the files you saved in step 2. Then delete the old checkout with all its
   worktrees. Do the same on every other computer with a clone.
10. **Check on a fresh clone.** Run
    `git clone https://github.com/Mark-lichman/HabitCrafts.git ~/habitcrafts-check`, then
    `cd ~/habitcrafts-check`, and run
    `git log --all --oneline -- assets/lessons pipeline/jp/drafts pipeline/jp/review 'pipeline/jp/fixtures/*/lesson_bundle.json' pipeline/jp/corrections.json pipeline/jp/particle_sentences.json pipeline/jp/particle_clozes.json pipeline/jp/particle_english.json pipeline/jp/uses.json | wc -l`.
    It must print `0`. This is End state 20. Then delete `~/habitcrafts-check` and
    `~/habitcrafts-rewrite.git`.
11. **Store the backup.** Move `~/habitcrafts-backup-before-rewrite.git` to storage that
    no sync tool shares, or delete it once the new history has run for a week with no
    problem.

## If something goes wrong

- **`git filter-repo` says the clone is not fresh.** Delete `~/habitcrafts-rewrite.git`
  and make it again with step 5. Do not add `--force`.
- **The check of step 10 prints more than `0`.** Some checkout pushed old commits after
  step 7. Run `git log --all --oneline` with the check's paths to find the branch, delete
  that branch on GitHub, and find the checkout that pushed it. Re-clone that checkout.
- **A fresh clone does not build.** Restore the old history from the backup: in
  `~/habitcrafts-backup-before-rewrite.git`, run
  `git push --force --all https://github.com/Mark-lichman/HabitCrafts.git` and
  `git push --force --tags https://github.com/Mark-lichman/HabitCrafts.git`. Push to the
  URL, not to `origin`: a mirror clone marks `origin` as a mirror remote. Then find the
  cause before you try again.
- **Old commits still open on GitHub by their id.** A plain clone does not fetch them,
  so End state 20 holds. To remove them from GitHub too, ask GitHub Support to remove
  cached views and old pull request refs for the repo.
