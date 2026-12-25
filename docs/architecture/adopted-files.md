# Adopted Files

The register required by `docs/standards.md` **S3**.

A file listed here has been edited by a human and has therefore left the generated bucket
**permanently**. It no longer gets the generated-code discount in review: verbosity, repetition and
deep nesting in an adopted file are findings, not expected noise.

Why a register rather than a commit message: the author and the reviewer are the same person weeks
apart, and the bucket question gets asked at review time, when a commit message is invisible. This is
the only bookkeeping in the standards, and S3 explains why it is worth the cost.

This file is the one authorship register. It has two parts, and together they answer the bucket
question for any file under `lib/`:

- **Hand-written folders**, below: code people wrote. It has no generated original, so it needs no
  adoption row.
- **Register**, further below: generated files a human has edited.

A file in neither part is generated output, and gets the generated-code discount in review.

## Hand-written folders

Code in these folders was written by people, never emitted by the builder. There is nothing to
adopt, so none of it gets a row in the Register. Review it exhaustively, with no generated-code
discount, against `docs/standards.md`. Authorship, not folder, decides this: a new folder of
hand-written code is added to this list in the change that creates it.

| Folder or file | What it holds | Lint fence |
| --- | --- | --- |
| `lib/custom_code/` | Custom actions and widgets, the seam between the app and FlutterFlow. | It holds the seam file, `analysis_options.yaml`, which sets the rules for every folder below. |
| `lib/components/pages/quiet_room_auth/` | The Quiet Room launch, login, password reset and sign-up screens. | A one-line `analysis_options.yaml` that includes the seam file. |
| `lib/components/pages/quiet_room_grammar/` | Quiet Room grammar, drills and speaking screens. | Same. |
| `lib/components/pages/quiet_room_lesson/` | Quiet Room lesson screen. | Same. |
| `lib/components/pages/quiet_room_library/` | Quiet Room library screen. | Same. |
| `lib/components/pages/quiet_room_mastery/` | Quiet Room study record, scheduling, sync and review screens. | Same. |
| `lib/components/pages/quiet_room_practice/` | Quiet Room practice screen and its speech services. | Same. |
| `lib/components/pages/quiet_room_today/` | Quiet Room Today screen. | Same. |
| `lib/components/pages/devices_page/` | The signed-in devices page, which lists each device that synced the study record. | Same. |
| `lib/quiet_room/` | Shared Quiet Room code: `reportCaught`, `LessonCatalog` and the Delete Account flow. | A one-line `analysis_options.yaml` that includes the seam file. |
| `lib/flutter_flow/quiet_room.dart` | The closed Quiet Room token layer and the single home for every colour value in the app. | **None.** It is the one hand-written file the fence does not cover: a folder file in `lib/flutter_flow/` would also lint the generated code beside it. Review it by hand. |

Quiet Room stays in `lib/components/pages/`, beside the generated screens it replaces route by
route, so the folder name alone does not say which bucket a file is in. This list does.

> Check before citing this list: `ls -d lib/components/pages/quiet_room_* lib/components/pages/devices_page lib/quiet_room lib/custom_code`
> shows the folders, and every one but `lib/custom_code` should hold an `analysis_options.yaml`.

## What does not belong here

- Hand-written code. `lib/custom_code/**` and `firebase/**/*.js` are always hand-written, never
  generated, and have nothing to adopt, so they get no row in the Register. The Dart ones are listed
  under "Hand-written folders" above. The 2026-07-27 check-in slider repair lives entirely in
  `lib/custom_code/widgets/checkin_slider_widget.dart` and is therefore not an adoption.
- Mechanical, tool-applied changes. `dart format`, `dart fix --apply`, and dependency codemods leave
  a file in the generated bucket (S3 corollary). Without that carve-out one `dart fix` run would
  adopt the whole tree.
- Deletions. Removing inherited code is the opposite of taking on its maintenance (S9).
- Files outside `lib/`. `android/`, `ios/`, `web/` and the Gradle files are platform scaffolding, not
  builder output, and are governed by `store-compliance` rather than by S3.

## Register

The rows dated 2026-07-28 come from one commit, `2a42c0f`, the first successful build after leaving
FlutterFlow. Each is a single line forced by a breaking change in `font_awesome_flutter` 11, which
introduced `FaIconData` and made `FaIcon` require it. There was no version of "make the app build"
that did not touch vendored framework code, which is exactly the case S3 says is worth paying for.

The rows dated 2026-09-26 and 2026-09-27 come from the Quiet Room build, and they are a different
kind of adoption: not forced by a dependency, but taken deliberately because the design direction
could not be expressed through the generated files as they stood.

The row dated 2026-10-27 comes from the anonymous-caller work for the speaking drill, not from the
Quiet Room build, and is a third kind of adoption: a security edit, taken so the drill's hidden
anonymous sign-in (PIN-9) never counts as a signed-in user.

The rows dated 2026-11-20 come from the web sync plan (`docs/plans/2026-11-19-jp-web-sync.md`,
Tasks 6 and 8). They make sign-in, sign-out and password reset work on the web, under the same
account as the phone (PIN-8).

The rows dated 2026-11-21 come from Phase 4 of the same plan (Tasks 11, 14 and 16). Task 14's nav,
model and action rows let the whole app open every route in a browser (End state 6, PIN-15):
`test/web_routes_smoke_test.dart` opens each route in Chrome and fails on any uncaught error. Task
11's push token row serves web push and reminders (PIN-6). Two of them sit in `lib/custom_code/`, which
the section above keeps out of the register. They are listed anyway because both actions still
carry the FlutterFlow custom-action header, so a builder sync would write its copy over them and
drop the web guard. Task 16 added a sign-out fallback to the profile row, for a web study store that
will not open (End state 7). The fallback moved to You's sign-out on 2026-12-24 (navigation and
journeys plan Task 11).

The rows dated 2026-11-28 come from the standards hardening plan
(`docs/plans/2026-11-28-habitcrafts-standards-hardening.md`, Tasks 14 and 15). The delete actions
now throw on a failed commit, so the group delete button must catch the error and tell the user
(S4). Since #385 the Delete Account button deletes the Auth user only and calls no delete action.

The rows dated 2026-12-04 come from the learning-mastery build
(`docs/plans/2026-11-30-learning-mastery-build.md`, Task 18). The Japanese goals moved to
`users/{uid}/jp_goals` (D7), so the old top-level `goals` collection and the life areas (D12) left
the habit screens, and its rules are closed. The deleted files (the `GoalsRecord`, the lifestyle
list, and the activity and removed-habit list items only the Lifestyle tab showed) get no row.

| File | Adopted | Edit | Why it was worth owning |
| --- | --- | --- | --- |
| `lib/flutter_flow/flutter_flow_choice_chips.dart` | 2026-07-28 | `FaIcon` to `Icon` at the chip avatar | Generic helper taking arbitrary `IconData` from callers, so `FaIcon` was always wrong here. `IconData` carries its own font family; a forced `FaIconData` cast would crash at runtime on any Material icon. |
| `lib/flutter_flow/flutter_flow_widgets.dart` | 2026-07-28 | `FaIcon` to `Icon` at the button icon | Same generic-helper reasoning. |
| `lib/flutter_flow/flutter_flow_icon_button.dart` | 2026-07-28 | `icon.icon` cast to `FaIconData?` | This one genuinely holds a FontAwesome icon it has just unwrapped, so the cast is correct rather than a workaround. |
| `lib/flutter_flow/flutter_flow_theme.dart` | 2026-09-26 | Colour and type layers replaced to implement Quiet Room; `of()` now resolves brightness | The export hardcoded `return LightModeTheme()`, so the app could not have a second palette at all. Quiet Room specifies two. Every legacy field name is kept as an adapter because 101 files read them, and each keeps its previous colour *role* so nothing legible becomes illegible. |
| `lib/main.dart` | 2026-09-26, 2026-11-20 | Added `darkTheme`, and `scaffoldBackgroundColor` on both themes; pinned `themeMode` to `light`. On 2026-11-20 (Task 6): sets the `JpSyncHost.askOwner` dialog, calls `attach()` so app resumes reach `JpSyncHost`, feeds the auth stream to `JpSyncHost.userChanged`, and calls `detach()` in `dispose` | `themeMode: ThemeMode.system` was already present with no `darkTheme` to select, so dark mode was inert. The scaffold colour is what makes the ground inversion total (direction §5.1); without it any Scaffold that does not name its own background falls back to Material grey, outside the palette. ⚠️ Nightfall is built and selectable but **not reachable at runtime**: the same change pins `_themeMode` to `ThemeMode.light`, so this supplied the machinery and then switched it off. One line to revert. A regenerate would also drop the `JpSyncHost` wiring, so the study record would never sync and the other-account ask would never show (PIN-8). |
| `lib/flutter_flow/nav/nav.dart` | 2026-09-27, 2026-11-20, 2026-11-21, 2026-12-04, 2026-12-05, 2026-12-08, 2026-12-10, 2026-12-11, 2026-12-13, 2026-12-13, 2026-12-13, 2026-12-13, 2026-12-14, 2026-12-17, 2026-12-23, 2026-12-23, 2026-12-23, 2026-12-24 | Five route builders repointed at Quiet Room screens; two new routes registered for the lesson and practice screens. On 2026-11-20 (Task 7): registers the `DevicesPageWidget` route that the profile page opens (since 2026-12-24, Task 11, You's Devices row opens it). On 2026-11-21 (Task 14): a route whose URL names a document shows a blank page until that document loads, in place of building the screen with no document. On 2026-12-04 (learning-mastery build Task 18): the create habit route takes no `prefillGoal` or `prefillGoalIcon` parameter. On 2026-12-04 (learning-mastery build Tasks 15 and 16): registers the All goals, goal tree, skill detail and small goal setup routes. On 2026-12-04 (learning-mastery build Task 24): registers the big goal route, which sets a big goal or pauses or drops one. On 2026-12-05 (learning-mastery build Task 17): registers the "I did it" and then-and-now routes, and the small goal setup route reads an `again` parameter. On 2026-12-08 (design update Task 2): registers the You page route `/quietRoomYou`, the nav bar's You tab. On 2026-12-10 (starter tree Task 8): registers the starter tree route `/quietRoomStarterTree`, which a link or a web reload opens (the quest tree pushes the screen directly). On 2026-12-11 (onboarding plan Task 1, #387): the `signupPage` route builds `QuietRoomSignupWidget` in place of the generated `SignupPageWidget`, under the same name and path, so the generated page stays in the tree unrouted. On 2026-12-13 (onboarding plan Task 9): signed in, `/`, `/homePage` and the error route wrap Today in `OnboardingGate` (`lib/quiet_room/onboarding/onboarding_gate.dart`), which sends an account to `/onboarding` until its onboarding is done. The `onboarding` route keeps its name and path and builds the Quiet Room `OnboardingPlaceholderWidget`, and the generated `OnboardingWidget` is deleted. On 2026-12-13 (onboarding plan Task 10, #394): the goal tree route `/quietRoomGoalTree` with no `goal` builds `NorthStarTreeWidget` (`lib/quiet_room/goals/north_star_tree_widget.dart`), the Goals tab, which draws the north star tree when any goal supports another and the main goal's tree otherwise. With a `goal` it still builds that goal's tree. On 2026-12-13 (onboarding plan Task 14): the `onboarding` route builds `FirebaseOnboardingWidget` (`lib/quiet_room/onboarding/onboarding_widget.dart`), the onboarding steps, in place of the placeholder, under the same name and path. On 2026-12-13 (onboarding plan Task 15): the `onboarding` route hands `FirebaseOnboardingWidget` the north star, goal, habit and tree steps (`firebaseOnboardingGoalSteps`, `lib/quiet_room/onboarding/goal_steps.dart`) as its steps after the level. On 2026-12-14 (onboarding plan Task 16): the `onboarding` route also hands `FirebaseOnboardingWidget` the first lesson step (`onboardingFirstDaySteps`, `lib/quiet_room/onboarding/first_day_step.dart`) as its last step. Since 2026-12-24 (navigation and journeys plan Task 13), the route hands `FirebaseOnboardingWidget` no step map: the screen asks only What will you study?, then opens the first practice session, then Today. `goal_steps.dart` and `onboardingFirstDaySteps` are deleted. On 2026-12-17 (lessons and learning tree plan Task 11): registers the Your tree route `/quietRoomYourTree` (`YourTreeWidget`, `lib/quiet_room/tree/your_tree_widget.dart`) and the lesson session route `/quietRoomLessonSession` (`LessonSessionPage`, `lib/quiet_room/lessons/lesson_session_page.dart`), which reads the lesson id from its `lesson` query parameter. It reads `from=tree` from its `from` query parameter as `fromTree`: a session marked as opened from Your tree pops back to that tree on See your tree. The home lesson card's Start lesson opens the lesson session route. Since 2026-12-23 (navigation and journeys plan Task 5), a lesson pill on Your tree, a row on the Library's Lessons chip and the home lesson card's All parts open the sheet lesson route instead. On 2026-12-23 (navigation and journeys plan Task 3): the old Japanese home's route and the Topics, Welcome back and seed confirmation routes are removed with no redirect, so each old path lands on the error route. Welcome back is a card on Today, the topic search lives in the Library's Search chip, and the Review session shows the seed confirmation in place. On 2026-12-23 (navigation and journeys plan Task 4): registers the sheet lesson route `/quietRoomSheetLesson` (`SheetLessonPage`, `lib/quiet_room/lessons/sheet_lesson_page.dart`), which reads the lesson id from its `lesson` query parameter. A link or a web reload opens it. On 2026-12-23 (navigation and journeys plan Task 6): the numbered lesson path route `/quietRoomLessons` and lesson page route `/quietRoomLessonPage` are removed with their screens and with no redirect, so each old path lands on the error route. A particle's Review the lesson and a Sheets row open the sheet lesson route instead. On 2026-12-24 (navigation and journeys plan Task 13): registers the How your tree grows route `/quietRoomTreeGuide` (`TreeGuidePage`, `lib/quiet_room/tree/tree_guide_page.dart`). `openTreeGuide` pushes it by name, and a link or a web reload opens it. | The generated screens are still routed for everything not yet converted, so the route NAMES are kept and only their builders change — renaming them would have broken every generated caller. Sharpest risk in the table alongside the theme: FlutterFlow regenerates this file on any route edit in the builder, and a round-trip would silently restore the old screens app-wide. A regenerate would also drop the devices route, so You's Devices row would open the error page, and the You route, so the nav bar's You tab would open the error page, and would restore the early build: a web reload of a chat or image screen keeps only the URL, and those screens read their document with `!`, so they would throw before it loads. A regenerate would also drop the starter tree route, so a web reload or link to `/quietRoomStarterTree` would open the error page. A regenerate would also point `/signupPage` back at the generated page, so "New here? Create an account" would open the old blue sign-up, and a new Google or Apple account made there would skip the account setup. A regenerate would also drop the start gate, so a new account would open an empty Today and never see onboarding, and would point `/onboarding` at a page whose files are deleted, so the build would fail. A regenerate would also point the Goals tab back at the main goal's tree, so a learner whose goals support a north star would lose the north star tree. A regenerate would also drop the Your tree and lesson session routes, so the Start lesson of the home lesson card and of the sheet lesson page would open the error page, and so would a web reload of `/quietRoomYourTree` or `/quietRoomLessonSession`. A regenerate that kept the route and dropped its `from` read would make See your tree push a second Your tree over the first, so Back would return to the first tree before it reached the screen beneath. Only a link or a web reload with `from=tree` reaches this arm, because no in-app tap sets the marker since Task 5. A regenerate would also drop the sheet lesson route, so a web reload or link to `/quietRoomSheetLesson` would open the error page. So would a lesson pill, a Lessons row and All parts. A regenerate would also drop the tree guide route, so `openTreeGuide` and a web reload or link to `/quietRoomTreeGuide` would open the error page. |
| `lib/app_state.dart`, `lib/index.dart`, `lib/components/pages/home_page/home_page_widget.dart`, `lib/components/pages/login_page/login_page_widget.dart`, `lib/components/pages/signup_page/signup_page_widget.dart` | 2026-12-13 | The `showOnboard` flag is retired (onboarding plan Task 9). `FFAppState` has no `showOnboard` and no longer reads the `ff_showOnboard` preference. The generated login and sign-up pages no longer set it, and the generated home page no longer reads it to push the onboarding page. `index.dart` no longer exports `OnboardingWidget`, whose files are deleted | The account's onboarding document (`users/{uid}/jp_profile/onboarding`) decides who sees onboarding now, on every device. The flag lived on one device and its only reader, the generated home page, is unrouted, so it never showed onboarding. A regenerate would restore the flag and the export of the deleted page, so the build would fail. |
| `lib/auth/firebase_auth/firebase_user_provider.dart` | 2026-10-27 | `loggedIn` is false for an anonymous Firebase user (`user != null && !user!.isAnonymous`) | The speaking drill signs in anonymously to call the scoring function (PIN-9). A FlutterFlow regenerate would restore `user != null`, and the router and every screen would treat that hidden user as signed in. |
| `lib/auth/firebase_auth/firebase_auth_manager.dart` | 2026-11-20, 2026-12-11, 2026-12-12 | Constructor seams for the auth instance, profile create and analytics; email sign-in calls the seam; a closed popup returns quietly and a blocked popup says to allow pop-ups; a web sign-in pins IndexedDB persistence; password reset trims the email and never reads a null `message`. On 2026-12-11 (onboarding plan Task 2, #385): `deleteUser` returns a `DeleteUserResult` and shows nothing itself. A sign-in older than five minutes re-authenticates first (the password through `askPassword`, or the same Google or Apple provider), and the clock and the phone's Google account picker are seams. On 2026-12-12 (onboarding plan Task 17, #410, ruling A): on the phone the recency check reads this device's ID token `authTime`, and a failed token read re-authenticates. The web keeps `metadata.lastSignInTime`, so no `await` comes before the re-auth popup | The web sign-in (End state 7) needs a Chrome test with Firebase faked, and the generated manager reached `FirebaseAuth.instance` directly. A regenerate would drop the seams, so `test/web_auth_test.dart` and `test/delete_account_test.dart` stop compiling, and would restore `e.message!`, which throws on an error with no message. A regenerate would also restore the generated `deleteUser`, which shows a snackbar on `requires-recent-login` and returns normally, so the page would carry on as if the account were gone (#385). |
| `lib/auth/firebase_auth/google_auth.dart` | 2026-11-20, 2026-12-11 | `googleSignInFunc` takes the auth instance and the platform as seams. On 2026-12-11 (onboarding plan Task 2): the phone's account picker moved into `googleAuthCredential`, which sign-in and the Delete Account re-authentication share | The same Chrome test drives the web popup path through these seams. The popup call stays ahead of any `await`, or the browser blocks it. A regenerate would drop `googleAuthCredential`, so the manager stops compiling. |
| `lib/components/pages/profile_page/profile_page_widget.dart` | 2026-11-20, 2026-11-21, 2026-11-28, 2026-12-04, 2026-12-11, 2026-12-24 | On 2026-12-24 (navigation and journeys plan Task 11, PIN-5): the page has no Devices entry and no Log Out. Both live on the You page (`lib/quiet_room/you_widget.dart`, hand-written), which runs the sign-out wipe. On 2026-12-04 (learning-mastery build Task 18): "My Habits" shows one panel of the user's habits, with no query of the retired `goals` collection. On 2026-12-11 (onboarding plan Task 2, #385): after the confirm, the Delete Account button calls `runDeleteAccount` (`lib/quiet_room/delete_account.dart`). It deletes the Auth user first, re-authenticating an old sign-in, and calls no `deleteAccountData`: the server trigger deletes the data. On any failure it shows why and stops, signed in with every record. Only a deleted account forgets the local study record and opens the launch screen. The confirm text reads "This will permanently delete" | You holds the one sign-out (PIN-5). A regenerate would bring back the generated Log Out, a second sign-out with no last sync and no wipe, so sign-out there on a shared browser would leave the study record behind. The generated Delete Account handler deleted the Firestore data before the Auth delete, and the Auth delete returned normally on `requires-recent-login`. So an old sign-in left an account with a login and no `users/{uid}`, which cannot sync (#385). A regenerate would restore that half-deleted account. |
| `lib/backend/push_notifications/push_notifications_util.dart` | 2026-11-21 | Registers the browser's FCM token with the existing `addFcmToken` function, so the scheduled push function can send reminders to the web (Task 11) | The generated stream asked for a token only on iOS and Android, so a browser never got push or reminders (PIN-6). A regenerate would restore that check, and web reminders would stop arriving with no error. |
| `lib/custom_code/actions/fetch_contacts_action.dart` | 2026-11-21 | Returns no contacts on the web (Task 14) | `flutter_contacts` has no web side, so its permission call never answers and the home page init that awaits it never finishes. A builder sync would restore the call. |
| `lib/custom_code/actions/open_notification_settings.dart` | 2026-11-21 | On the web, asks the browser for notification permission in place of opening the phone's settings (Task 14) | A browser has no app settings page for the native call to open, so the profile page's Notifications row did nothing on the web. A builder sync would restore the native call. |
| `lib/components/habit_components/habit_explore_list_item/habit_explore_list_item_model.dart`, `lib/components/habit_components/new_habit_component/new_habit_component_model.dart` | 2026-11-21 | The Expandable controller is nullable behind the same getter and setter, and `dispose` skips it when the widget never set it. The new habit model no longer disposes the Autocomplete's focus node (Task 14). The lifestyle list model had the same edit until the learning-mastery build deleted it (Task 18) | A page creates and disposes each of these models even when it never builds the widget (an empty list, a step not reached). The generated `late` field then threw `LateInitializationError` on leaving the explore and create habit pages, and the second focus node dispose asserted. A regenerate would restore both, and the route smoke test would fail on those two pages. |
| `lib/components/pages/create_habit_page/create_habit_page_widget.dart`, `lib/components/pages/create_habit_page/create_habit_page_model.dart`, `lib/components/pages/home_page/home_page_widget.dart`, `lib/components/habit_components/goal_habit_list_item/goal_habit_list_item_widget.dart`, `lib/components/profile_components/profile_goal_habit_list_item/profile_goal_habit_list_item_widget.dart`, `lib/components/habit_components/single_unactive_habit_list_item/single_unactive_habit_list_item_widget.dart`, `lib/components/pages/progress_page/progress_page_widget.dart`, `lib/backend/schema/habits_record.dart` | 2026-12-04 | The habit screens no longer read or write the top-level `goals` collection (learning-mastery build Task 18, D7). Create and edit habit have no goal field and write no `goal` reference, and the habit record no longer carries one. Home lists every unfinished habit of the user in one column, and the profile shows every habit in one panel, in place of one group per goal. The progress page has no Lifestyle tab (D12). The `GoalsRecord` file and its queries are deleted | The rules now deny every client access to `goals`. A regenerate would restore `GoalsRecord`, the goal field and the per-goal lists. Their queries would then fail on the closed rules, so home and profile would show a spinner in place of the habits, and creating a habit would stop at the goal write. |
| `lib/components/group_components/group_manage_list_item/group_manage_list_item_widget.dart` | 2026-11-28 | The REMOVE GROUP button calls `deleteGroupCascade` inside `try`. It shows "Group Deleted" only on success. On any error it calls `reportCaught` and shows "Could not delete the group. Please try again." (Task 14) | The generated handler awaited the delete steps with no `try`, so a failed delete stopped with no message. A regenerate would restore the inline steps, and a failed delete would again leave the user with no message and no report. |
| `lib/components/pages/home_page/home_page_widget.dart` | 2026-12-17 | The home page label for the day's mix reads "Daily Practice", in place of the old lesson name (lessons and learning tree plan Task 14, PIN-15) | The app calls the day's mix daily practice everywhere, and a lesson now means a 10 to 15 minute cut of a sheet. A regenerate would restore the old label on the generated home page. The page is unrouted, so no learner would see it, but the plan's End state 10 rename check would fail. |

**Consequence to remember:** these are now maintained by hand. The next Flutter or
`font_awesome_flutter` upgrade that would have arrived as a clean regenerated file arrives here as a
manual merge instead. `flutter_flow_theme.dart` and `nav/nav.dart` are the sharpest cases, because
FlutterFlow regenerates both on ordinary builder edits — a theme change or a route change — and
either round-trip would silently revert Quiet Room across the whole app.

> Check before citing this table: `git log --oneline -- <path>` for any row, and this, to find
> generated files carrying human commits that are missing a row:
>
> ```sh
> git log --diff-filter=M --name-only --format= 2dd8e10..HEAD -- \
>   'lib/components/**' 'lib/chat_groupwbubbles/**' 'lib/backend/schema/**' 'lib/flutter_flow/**' \
>   'lib/auth/**' \
>   | sort -u
> ```
