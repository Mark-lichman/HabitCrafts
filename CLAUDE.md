
📚 **Durable engineering lessons live in `docs/learnings/`** — one fact per Markdown file, provenance-tagged frontmatter. Before changing a subsystem, read the lessons that name it (plain Read/Grep, or ranked retrieval via the `work-audit-refine` plugin's `war-memory` query).

📏 **Hand-written code follows `docs/standards.md`** (S1 to S13). A second way to do one thing the code already does is a finding (S13): reuse the existing helper, never add a twin.

🧭 **Plans name what they reuse.** Every plan task that draws, loads, opens or counts something names the existing helper it reuses, or says "none exists".

## Checks

Flutter is at `/c/src/flutter/bin/flutter` (Dart at `/c/src/flutter/bin/dart`). It is not on PATH in every shell, so use the full path.

CI (`.github/workflows/ci.yml`) runs these. Run the ones your change touches before you commit:

```sh
/c/src/flutter/bin/dart format --output=none --set-exit-if-changed .
/c/src/flutter/bin/flutter analyze --no-fatal-infos --no-fatal-warnings
bash tool/check_lint_counts.sh
/c/src/flutter/bin/flutter test
pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests -q      # after: python -m venv pipeline/.venv, pip install -r pipeline/jp/requirements-test.txt
node --test firebase/speech_functions/*.test.js firebase/sheet_functions/*.test.js
npm ci --prefix firebase/rules-tests && npm --prefix firebase/rules-tests test   # Firestore and Storage rules, on the emulator
```

- Show the command output as evidence. "Tests pass" without output is not evidence.
- Chrome platform tests (`--platform chrome`) hang on this Windows machine without a local flutter_tools patch. Linux CI runs them. See the lesson in `docs/learnings/`.
- `flutter analyze` prints a different separator on Windows than on Linux CI. Never grep its output for a dash.

## Branches

- Never push to `main`. Every change reaches `main` by a pull request.
- Small work: a `fix/`, `feat/` or `docs/` branch, then a pull request to `main`.
- WAR runs: one `dev/<date>-<topic>` working branch per plan, with one pull request to `main` at the end. Plans live in `docs/plans/`.
- Remove a worktree once its branch merges: `git worktree remove <path>`.

## Firebase

- There is one project, `tiny-habits-jf61nl`, and it is production. There is no staging.
- Every `firebase` command names the project with `--project`. Read `docs/deploy.md` first.
- Ask before any `firebase deploy`.
- The web deploy workflow ships hosting only. A Cloud Functions change needs a manual functions deploy.
- Rules use the `signedIn()` helper, never bare `request.auth`.

## Phone builds

- Mark's phone runs the app id `com.reddevinc.habitcrafts.quietroom`. A phone build uses that id and a build number above the installed one.
- Some behavior only shows on a real device (pronunciation scoring, the microphone). Say so when a change needs a phone check.

## Where things are

- `lib/`: the Flutter app. `test/`: its tests.
- `pipeline/jp/`: the Japanese lesson pipeline and its evals.
- `firebase/`: rules, Cloud Functions and rules tests.
- `docs/testing/journeys.md`: the user journeys a change must not break.
- `docs/architecture/`: how the app fits together.

# Compact instructions

When you compact, keep: the branch and worktree in use, the plan and phase in progress, failing check output, and any open question for Mark.
