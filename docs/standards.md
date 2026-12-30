# HabitCrafts Coding Standards

Thirteen rules. Each is stated here **once**, carries a stable ID (`S1`..`S13`), and names the surface
that enforces it in one `Enforced by:` line. That line names the real check file, or says "review
only" when no tool can decide the rule and the review skill carries it.

Companions: `docs/architecture/` says what the system is, `docs/testing/` says what must be proven,
and `.claude/skills/cto-review/` says how a change is inspected. This file says what good code here
looks like *before* it reaches review.

## Why this file is shaped the way it is

**Part of the Dart in `lib/` is hand-written**: Quiet Room in `lib/components/pages/quiet_room_*`,
plus `lib/components/pages/devices_page/`, `lib/custom_code/`, `lib/quiet_room/` and
`lib/flutter_flow/quiet_room.dart`. Authorship, not folder,
decides which rules apply, and `docs/architecture/adopted-files.md` is the one register of it.
Everything else in `lib/` is FlutterFlow output: a build artefact this repository inherited on
2026-07-26 and now owns. The `firebase/` JavaScript is hand-written too and sits outside this count.

> The split moves with every commit, so this file records no number for it. Measure it in lines of
> Dart under `lib/`, blank and comment lines included. Hand-written lines:
> `find lib/components/pages/quiet_room_* lib/components/pages/devices_page lib/custom_code lib/quiet_room lib/flutter_flow/quiet_room.dart -name '*.dart' 2>/dev/null | xargs cat | wc -l`.
> All lines: `find lib -name '*.dart' | xargs cat | wc -l`.

So these standards do two jobs, and only two:

1. Govern how the hand-written code is written.
2. Govern how you decide to take ownership of any of the generated remainder.

That second job is why the usual advice inverts here. "Match the surrounding style" is good counsel
in a codebase written by people with taste. It is bad counsel in one where the surrounding style was
emitted by a tool that is no longer the source of truth.

**One maintainer.** No rule below may require a second person to enforce it.

---

## S1. Omakase lints, stricter at the seam

`package:flutter_lints` stays as shipped. `dart format` is the only style authority in the project,
so layout is not a matter of opinion here and there is no hand-tuned rule list to argue about.

The tailoring is one extra file, `lib/custom_code/analysis_options.yaml` (the seam file), which
governs hand-written Dart only. The analyzer resolves the *nearest enclosing* options file per
directory, so the root file stays permissive for the inherited backlog while the seam runs strict.

**The fence is per folder.** Each hand-written folder carries its own `analysis_options.yaml` whose
only content is an `include:` of the seam file: every `lib/components/pages/quiet_room_*` folder and
`lib/components/pages/devices_page/` (`include: ../../../custom_code/analysis_options.yaml`), and
`lib/quiet_room/` (`include: ../custom_code/analysis_options.yaml`). A new hand-written folder gets
its file in the change that creates it. The one hand-written file the fence does not cover is
`lib/flutter_flow/quiet_room.dart`: a folder file in `lib/flutter_flow/` would also lint the
generated code beside it. The list of hand-written folders lives in
`docs/architecture/adopted-files.md`, under "Hand-written folders". CI invokes
`flutter analyze --no-fatal-infos --no-fatal-warnings`, which means **`error` is the only severity
that stops a push. A `warn` fence blocks nothing.**

Two severity groups, and the split is the whole design:

- **Fatal.** A rule is promoted to `error` only once it is at **zero violations** at the seam. Such a
  fence cannot fire except on code written after it existed, so it costs nothing on day one and holds
  a clean line from that day forward. `empty_catches`, `cancel_subscriptions`, `close_sinks`,
  `use_build_context_synchronously`, and `avoid_empty_else` qualified on 2026-09-14. The fatal block
  of the seam file lists every rule promoted since.
- **Ratchet.** A rule with live violations stays at `warning` and carries its **count** in the file.
  Clear the count, then promote it. Promoting it while it is red is how a gate gets disabled the
  first time it is inconvenient. A ratchet with no number is a wish, so the numbers are recorded with
  the command that reproduces them.

Rules are added **at the seam, never to the root file**. Widening the fence to generated code is a
separate decision with a separate cost, tracked at the bottom of this document.

> Verify the fence is live, not decorative: `bash tool/fence_positive_control.sh` plants one
> violation in each fenced folder and expects the analyzer to fail on it. CI runs it on every push.

Enforced by: lib/custom_code/analysis_options.yaml (the seam file and its fatal block), the `flutter analyze` step of .github/workflows/ci.yml (fatal rules), tool/check_lint_counts.sh (ratchet counts), tool/fence_positive_control.sh (the fence is live), and tool/standards_fence_doc.test.sh (this section names every fenced folder).

## S2. Hand-written code sets the house style; generated code does not

New hand-written code must not replicate the patterns the builder emitted:

- business logic inside `build()`
- thousand-line widget methods
- `FFAppState` used as an argument-passing channel between screens instead of route parameters
- record getters coercing null to a type default (`int get height => _height ?? 0`)

**"The file next to it does this" is not a justification when the file next to it was generated.**

Generated code also has no intent. When a question turns on whether some behaviour was deliberate,
the code cannot answer it and must not be read as if it can. The arbiter is
`docs/testing/journeys.md`. If the journeys are silent, the answer is "undecided", and the change
should decide it and record the decision rather than infer intent from generated structure.

Enforced by: review only (the `generated-vs-written` category of `.claude/skills/cto-review/`).

## S3. Adopt a file, or leave it alone

Touching generated code is a deliberate act of adoption, not an accident of editing.

- **Surgical fix**, or **full rewrite into house style**. Never a half-adopted file, because the next
  reader cannot tell which half still deserves the generated-code discount.
- Adoption is **one-way and permanent**. From the first human edit onward you own that file: you
  maintain code you did not write and cannot re-derive, and every future framework or Firebase
  upgrade that would have arrived as a clean regenerated file now arrives as a manual merge against
  conventions that are not yours.
- That cost is real, permanent, and compounding, **and sometimes worth paying.** Say which, and why,
  in the commit.
- Record every adoption in `docs/architecture/adopted-files.md`. This is the only bookkeeping in this
  document, and it earns its place because the author and the reviewer are the same person weeks
  apart: a commit message is invisible at the moment the bucket question actually gets asked.
- **A partial cut is an adoption too.** A commit that deletes lines inside a generated file it keeps
  has edited that file by hand, so the file needs its register row. Deleting a whole file is not an
  adoption (S9).

**Corollary: a mechanical, tool-applied change does not adopt a file.** `dart format`, a
`dart fix --apply` pass, and a dependency-driven codemod all leave a file in the generated bucket.
Without this carve-out, running `dart fix` once would silently adopt the entire tree and there would
be no generated bucket left to discount.

Enforced by: review only (the `generated-vs-written` category of `.claude/skills/cto-review/` resolves each touched file against `docs/architecture/adopted-files.md`).

## S4. No silent success

Every failure gets exactly one destination: **the user sees it**, **a real handler records it**, or
**it throws**. The fourth option, where the code continues as though nothing happened, is how this
project's three worst defects survived for months. Deletion, search indexing, and the onboarding drip
each ran doing nothing, behind a `catch` that logged and returned success.

Banned in hand-written code:

- `?? defaultValue` on a load-bearing value. If correct code cannot produce null there, the `??` is
  hiding the bug that did. Absence that is genuinely possible gets an explicit branch.
- `try { ... } catch { return defaultValue }`, and `.catchError((_) => [])`. The caller believes it
  received real data.
- Returning an empty collection on a failed read. **"You have no habits" and "we could not load your
  habits" must never be the same pixels.**
- A default parameter value standing in for an argument the caller was required to pass. If omitting
  it is a bug, make the parameter `required`.

**A `catch` has one of three endings, and no fourth.** In hand-written code every `catch` clause, and
every bare `on Type` clause, does exactly one of these:

- It calls `reportCaught(error, stack, reason: ...)` from `lib/quiet_room/report_caught.dart`. That is
  the one helper for recording a handled error. On a phone it records a non-fatal in Crashlytics, and
  on the web it prints the reason to the console. `FlutterError.reportError` is not the way: `main.dart`
  routes it to the fatal path, so a handled error would count as a crash on a phone.
- It rethrows or throws, so the caller finds out. Deletion paths take this ending after they report.
- It carries a `// quiet:` comment that gives the reason the error is safe to drop, for example
  `// quiet: best-effort cleanup, the next launch retries it`. A bare empty or logging-only catch is
  not an ending. `empty_catches` stops the empty one, and the catch-endings count stops the rest.

Fallbacks are correct for genuinely optional display fields, for deliberate platform degradation
**where the user is told**, for loading states, and for non-critical enhancements that degrade
gracefully. The distinguishing question is always the same: **if this fallback fires, does anyone
find out?** If the answer is no and the value is load-bearing, it is a defect.

Enforced by: tool/standards/catch_endings.dart (counts each `catch` and bare `on Type` clause with no ending), recorded in tool/standards_counts.txt and compared by tool/check_standards_counts.sh in the `standards-checks` job of .github/workflows/ci.yml (which fails on any change in the count), and `empty_catches` in lib/custom_code/analysis_options.yaml (fatal). The banned fallbacks are review only (the `error-surface` category of `.claude/skills/cto-review/`).

## S5. Put the thinking where a test can reach it

If logic cannot be called from `test/unit/` without a `WidgetTester`, it is in the wrong file.

- Shared hand-written logic, the logic more than one screen uses, goes to `lib/quiet_room/`, the
  same home S13 names.
- `lib/flutter_flow/custom_functions.dart` and `lib/actions/actions.dart` stay the home for
  generated-side logic only: the pure computation and the shared actions of the FlutterFlow screens.
- Platform APIs go to `lib/custom_code/actions/`.
- Widgets stay thin. They arrange; they do not decide.

This is the structural rule that makes the tier ladder in `docs/testing/README.md` reachable at all.
The cheapest tier can only ever cover what is callable from it, so every decision buried in a
`build()` method is a decision that only the slowest tier can reach.

Enforced by: review only (the `generated-vs-written` category of `.claude/skills/cto-review/`). The screen-folder import count under S13 catches one case: a file in lib/quiet_room/ that imports from a screen folder.

## S6. Every widget owns what it creates

- **No stream creation inside `build()`.** A `..listen` cascade in `build()` attaches an
  uncancellable subscription on every rebuild. Streams belong in `initState` or the model, with the
  subscription cancelled in `dispose()`.
- Every `StreamSubscription` is cancelled. Every `TextEditingController`, `ValueNotifier`,
  `AnimationController` and `FocusNode` a class creates is disposed, and every `StreamController` it
  creates is closed.
- Every async callback that writes after an `await` carries a `mounted` guard.

`StreamBuilder` and `FutureBuilder` manage their own subscriptions and are exempt. S1's fatal
`cancel_subscriptions`, `close_sinks`, and `use_build_context_synchronously` catch the mechanical
half of this at the seam, and the disposal count catches a created field with no `.dispose()` or
`.close()` call. A stream created in `build()`, and a write after an `await` that no lint sees, are
a review question.

Enforced by: tool/standards/disposal.dart (the disposal count), recorded in tool/standards_counts.txt and compared by tool/check_standards_counts.sh in the `standards-checks` job of .github/workflows/ci.yml (which fails on any change in the count), and `cancel_subscriptions`, `close_sinks` and `use_build_context_synchronously` in lib/custom_code/analysis_options.yaml (fatal). The rest is review only (the `client-lifecycle` category of `.claude/skills/cto-review/`).

## S7. Say it in the user's words

Names come from the domain the user lives in: habit, check-in, streak, group, reminder.
`group_member_states_with_previous_checkins_removed` is what a builder emits when it names a function
after its implementation. A person would not say that out loud, so do not write it down.

This governs new names only. Renaming an inherited identifier is an adoption under S3, with the cost
that implies.

Enforced by: review only. No tool can tell a domain name from an implementation name.

## S8. A comment that asserts a fact carries the command that checks it

Any comment claiming a count, a state, or a known defect ships with the invocation that settles it.
`ci.yml` and the review skill's "Check before citing" predicates already work this way; it is now the
standard, and this document obeys it too.

```dart
// 19 actions as of 2026-09: `ls lib/custom_code/actions | grep -v index.dart | wc -l`
```

**Facts frozen in prose go false exactly when the project succeeds.** A comment citing a defect that
has since been fixed is worse than no comment, because it spends the credibility that the correct
comments beside it depend on. This project has already shipped one pair of documents disagreeing
about its own analyzer counts.

Enforced by: review only (the `doc-accuracy` category of `.claude/skills/cto-review/`).

## S9. Delete it, git remembers

Unreachable code is deleted. Not commented out, not left behind a disabled flag, not kept "for
later."

Two standing examples, both inherited. `free_trial_screen_widget.dart` is 675 lines of marketing for
a subscription tier that exists in no other form: no payment dependency in `pubspec.yaml`, no
entitlement field on any record, no billing collection, and nothing that navigates to the screen.
`lib/flutter_flow/random_data_util.dart` is 3,066 lines of builder scaffolding.

Deleting a whole inherited file is **not** an adoption under S3. A partial cut inside a file you
keep is an adoption (S3). Adoption is taking on maintenance; deletion is the opposite of that.

**Exemptions.** A file stays only if it is listed here with a reason and the condition that retires
it. The list is short on purpose, and an unlisted unreachable file is a finding.

1. `lib/components/pages/quiet_room_mastery/leitner.dart` has no caller in app code, and only
   `test/fsrs_test.dart` builds a `LeitnerScheduler`. Plan decision D13 of
   `docs/plans/2026-11-02-jp-mastery-queue.md` kept it as the fallback behind the same `Scheduler`
   interface as FSRS-6. The switch condition: use it if the vendored FSRS ever drifts from py-fsrs.
   Delete it when that fallback is no longer wanted.

> Verify the file is still unreachable: `grep -rn 'leitner.dart\|LeitnerScheduler' lib test`

2. `lib/quiet_room/goals/starter_tree.dart` has no caller in app code since the starter tree page
   retired. Only `test/starter_tree_test.dart` and `test/opm_goals_sync_test.dart` import it.
   PIN-11 of `docs/plans/2026-12-26-two-trees-and-design-gaps.md` keeps it as the template data
   that the goals OPM sync test checks against `docs/opm-goals.md`. Delete it when no plan wants
   starter templates, together with those two tests and the existence check in
   `test/old_trees_retired_test.dart`.

> Verify the file is still unreachable: `grep -rln 'goals/starter_tree.dart' lib test`

Enforced by: tool/standards/unreachable.dart (counts each hand-written file that no app file imports, minus this exemption list), recorded in tool/standards_counts.txt and compared by tool/check_standards_counts.sh in the `standards-checks` job of .github/workflows/ci.yml (which fails on any change in the count).

## S10. A green check must have asserted something

- Every suite carries a positive control. If the emulator is not running, the suite fails loudly
  rather than skipping silently.
- **Tests describe intended behaviour, not current behaviour.** Several documented journeys are known
  broken. A red test for a known defect is the correct state. Weakening an assertion to turn a suite
  green is never the fix.
- Never point a test at the production Firebase project. The guard is a hardcoded refusal on
  `tiny-habits-jf61nl`, not a warning in a README. `refuseProductionFirebase` in
  `test/flutter_test_config.dart` fails any Dart test while `Firebase.apps` holds an app on that
  project. `firebase/rules-tests/_project_guard.js` throws when `GCLOUD_PROJECT` names it, and every
  rules test takes its project id from that file. `tool/migrate_practice_days.mjs` has no default
  project and exits without `--project`. A new reference to the id in a test fails the prod-refs
  count.

`test/` exists and CI runs `flutter test` over it, so the unit and widget tiers assert something on
every push. `firebase/rules-tests/` proves the Firestore and Storage rules on the emulators, and CI
runs it in the `firestore-rules-tests` job. There is still no `integration_test/` tier, so no end-to-end journey
runs against an emulator. Only one Cloud Function is proven on one:
`firebase/rules-tests/delete_cascade.test.js` runs the real `deleteAllUserData` trigger on the
Functions emulator. No other function has an emulator test. CI's test step still carries
its "no tests" warning branch for the day `test/` is empty. Retiring the remaining gaps is the job
of the tiers in `docs/testing/README.md`.

> Verify: `ls test/ firebase/rules-tests/ integration_test/ firebase/test/ 2>&1`

Enforced by: test/flutter_test_config.dart (the Dart refusal, proven by test/production_refusal_test.dart), firebase/rules-tests/_project_guard.js (the rules-test refusal, proven by firebase/rules-tests/project_guard.test.js), tool/migrate_practice_days.mjs (no default project, proven by tool/migrate_practice_days.test.mjs), and tool/standards/prod_refs.sh (counts test references to the live project), recorded in tool/standards_counts.txt and compared by tool/check_standards_counts.sh in the `standards-checks` job of .github/workflows/ci.yml (which fails on any change in the count). The positive-control and intended-behaviour bullets are review only (the `test-adequacy` category of `.claude/skills/cto-review/`).

## S11. A dependency is a promise you are making

A new package needs a written reason and an answer to one question: **what happens when this goes
unmaintained?**

This project is already paying that bill twice over. `dropdown_button2` is pinned to a FlutterFlow
fork at a raw commit SHA, so its upstream is a third party's branch rather than a published package.
And the app previously hotlinked images out of a third party's Firebase bucket that later went dark,
taking the check-in slider's artwork with it.

"Resolvable" is not "safe." `flutter pub outdated` reports the newest version, not the smallest one
that fixes your problem. Prefer the minimal bump, verify the whole line, and treat any bump to a
plugin with platform-specific implementations as unverified on iOS until TestFlight.

Enforced by: review only (the `dep-discipline` category of `.claude/skills/cto-review/`, which fires on any change to `pubspec.yaml`, `pubspec.lock` or a `package.json`).

## S12. A comment gives the reason; a plan ID only sits beside it

A comment in hand-written code says **why**, in plain words that a reader with no other document open
can follow. A plan ID (`PIN-8`, `D13`, `Task 7`) is a pointer to where the reasoning was argued. It
never replaces the reasoning.

- Write the reason first, and put the ID after it, as a pointer. For example, the comment
  `// Await the commit so a failed delete reaches the caller (PIN-4).` is right, and a comment that
  is only an ID, such as `// PIN-4`, is a finding.
- Name the source plan once per file, in the file header, by its path. A bare ID is ambiguous
  because PIN numbers restart in every plan, and a plan path is what makes one resolvable.
- Fix a bare ID when you touch the line. There is no bulk rewrite: churning several hundred comment
  lines would hide real changes in the diff and gain nothing.
- A comment that asserts a fact still carries its command (S8). A reason that has stopped being
  true is deleted, not left to mislead.

> Count the comment lines that cite a plan ID, to see the backlog:
> `grep -rnE '//.*(PIN-[0-9]+|\bD[0-9]+\b|Task [0-9]+)' lib/components/pages/quiet_room_* lib/components/pages/devices_page lib/custom_code lib/quiet_room | wc -l`

Enforced by: review only (the `generated-vs-written` category of `.claude/skills/cto-review/`). The command above measures the backlog, and no check gates it, because a bare ID is fixed only when its line is touched.

## S13. One obvious way, in the domain's words

Each concern in hand-written code has one obvious way to do it, and it has a name from the domain,
not from its implementation (S7 covers the names a user sees).

- **Before adding a second way, use or extend the first.** Two loaders for one asset file, or two
  ways to report a handled error, are how a fix lands in one place and not the other. Handled errors
  go through `reportCaught` (S4). Lesson and grammar JSON goes through `LessonCatalog` in
  `lib/quiet_room/lesson_catalog.dart`, which parses each file once into typed classes.
- **Shared hand-written code lives in `lib/quiet_room/`.** It does not grow inside a screen folder
  that a second screen then imports from.
- **Type the data you own.** Prefer a small class with named fields to `Map<String, dynamic>` for
  data this repository defines. Data that arrives as a map from Firestore or SQLite stays a map at
  that edge and becomes typed once, at the parse.
- **Name the thing a person would name.** `LessonCatalog` and `reportCaught` say what they do in the
  words someone would use to ask for it.

> Count the second loaders and the screen-folder imports:
> `dart run tool/standards/one_way.dart`. It prints each site, then the `asset-decodes` and
> `screen-imports` counts, which must match `tool/standards_counts.txt`.

Enforced by: tool/standards/one_way.dart (the asset-decode and screen-import counts), recorded in tool/standards_counts.txt and compared by tool/check_standards_counts.sh in the `standards-checks` job of .github/workflows/ci.yml (which fails on any change in either count). A second way of any other kind, and the typed-data and naming bullets, are review only (the `one-way` category of `.claude/skills/cto-review/`).

---

## Where a rule lives

**One rule, one home.** The failure this prevents is three documents saying the same thing in
different words, drifting apart, and none of them being trusted afterwards.

| Surface | Owns |
| --- | --- |
| `docs/standards.md` (this file) | The rule. The only place a standard is *stated*. |
| `.claude/skills/cto-review/` | Detection: how to find a violation in a diff and how to tier it. Cites `S1`..`S13`; never restates them. |
| `analysis_options.yaml` (root and seam), `.github/workflows/ci.yml`, the counters in `tool/standards/` with their counts in `tool/standards_counts.txt` | Anything mechanically checkable. Each rule's `Enforced by:` line names its checks. |

The governing rule: **if a standard can be a lint, it must be a lint and not prose.** Prose is what
you fall back on when no tool can decide the question.

## Deliberately left open

- **Clearing the analyzer backlog.** Running `dart fix --apply` across the tree would let warnings go
  fatal globally rather than only at the seam. Deferred, not rejected: the cost is a very large diff
  across generated files at a moment when there are no tests to catch a regression. Gate it behind
  the first working test tier. Per S3 it adopts nothing.
- **Clearing the seam ratchet.** The ratcheted rules still carry live warnings. Each rule's count is
  recorded in `lib/custom_code/analysis_options.yaml`, and the count is a snapshot, so re-measure it
  before citing: `flutter analyze lib/custom_code/ | awk '{print $1}' | sort | uniq -c`. An unawaited
  Future in a deletion path has the same failure shape as S4 in a path this project has already
  shipped broken once, so it gets a test before the fix.
- **Feature-first organisation.** `lib/chat_groupwbubbles/` is the one part of the tree organised by
  feature rather than by kind. If the codebase ever moves that way, it is the precedent. Until then,
  new code follows the placement map in `docs/architecture/02-module-map.md`.
