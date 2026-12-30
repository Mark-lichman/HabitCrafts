# HabitCrafts User Journeys

The behavioural baseline. Each journey is the specification a test asserts against.

## How to read this

**These journeys are derived from source, not from observation.** The app has not yet been run —
the first build is still being repaired. Steps and assertions describe what the code says should
happen. Each will need confirmation against the running app, and anything contradicted by
observed behaviour should be corrected here first, then in the test.

**Status values:**

- `WORKS` — confirmed against a running build
- `UNVERIFIED` — derived from source, never observed
- `BROKEN (#n)` — a defect is known and ticketed; the journey cannot complete as written

Nothing is `WORKS` yet, because nothing has been run.

**Assertions describe intended behaviour.** Where a journey is `BROKEN`, the assertions describe
what *should* happen. Those tests will fail until the issue is fixed. That is correct.

---

## J1 — First run and sign up

**Actor:** new user · **Status:** UNVERIFIED

**Preconditions:** app freshly installed, no session.

**Steps:** launch → `/initialPage` → Sign Up → enter email and password → `/onboarding` → complete
onboarding → `/homePage`.

**Assertions:**
1. A cold launch with no session lands on `/initialPage`, not `/homePage`.
2. Sign-up creates exactly one `users/{uid}` document whose id equals the Firebase Auth uid.
3. `created_time` is set; `display_name` and `email` are populated from the sign-up form.
4. Onboarding is shown until it is done. `users/{uid}/jp_profile/onboarding` holds the step and
   `done`, so a restart or another device resumes it. Once `done` is true, a launch goes straight
   to `/homePage` (onboarding plan 2026-12-11, Task 9).
5. EULA acceptance is recorded in `FFAppState.eulaAccepted`.

**Data:** `users`

---

## J2 — Sign in, sign out, password reset

**Actor:** returning user · **Status:** UNVERIFIED

**Steps:** `/initialPage` → Login → credentials → `/homePage`. Separately: Login → Forgot Password
→ `/forgotPassword` → submit email.

**Assertions:**
1. Valid credentials land on `/homePage`; the session persists across a cold restart.
2. Invalid credentials surface an error and remain on `/loginPage` — they do not hang on a spinner.
3. Google Sign-In completes and reuses the existing `users/{uid}` when the email matches.
4. Sign-out returns to `/initialPage` and clears the session.
5. Password reset submits without error for both known and unknown emails, and does not disclose
   which is which.

**Data:** `users`, Firebase Auth

**Note:** no route sets `requireAuth` (#6), so a signed-out user reaching `/profilePage` by URL or
deep link is not redirected. Assertion 6, once #6 lands: any signed-in-only route reached without a
session redirects to `/initialPage` and returns to the intended destination after login.

---

## J3 — Create a habit

**Actor:** signed-in user · **Status:** UNVERIFIED

**Steps:** `/exploreHabitsPage` → pick a suggestion → `/createHabitPage` → set behaviour, why,
celebration, icon, category → optionally set a reminder → save.

**Assertions:**
1. Saving creates one `habits` document with `user` set to the caller's `users/{uid}` **reference**,
   not a uid string.
2. `behavior`, `why`, `celebration`, `created_time` persist as entered.
3. `icon`, `category` are stored as DocumentReferences that resolve. No `goal` field is written,
   and nothing is read from or written to the retired `goals` collection.
4. `is_finished` is false on creation.
5. Setting a reminder creates one `reminders` document with `hour_local` and `minute_local` — the
   fields the scheduler queries — and links it via `habits.reminder`.
6. The new habit appears in the profile 'Your habits' panel without a manual refresh. Today
   (`/homePage`) has no habit card, so it does not list the habit.

**Data:** `habits`, `reminders`, `user_activity`

---

## J4 — Daily check-in

**Actor:** signed-in user · **Status:** BROKEN (#20)

**Steps:** `/groupsPage` → check-in → set feeling on the slider → enter what went well and what
needs improvement → optionally share to group → submit.

**Assertions:**
1. Submitting creates one `checkins` document with `user` as a reference and `date` set.
2. `feeling` equals the value the slider **currently displays**.
3. `what_went_well` and `what_needs_improvement` persist as entered.
4. With share-to-group enabled, `group` is set and the check-in appears in that group's feed.
5. A second check-in in the same session starts from a neutral slider state, and submitting without
   touching the slider does not record the previous check-in's value.

**Currently fails at 2 and 5.** `FFAppState.checkinSliderValue` is never reset, so the widget
shows the first emoji while the stored value is whatever was last selected (#20).

**Data:** `checkins`, `user_activity`, `group_member_state`

---

## J5 — Finish a habit

**Actor:** signed-in user · **Status:** BROKEN (#14)

**Steps:** `/profilePage` → open a habit in the 'Your habits' panel → Finish.

**Assertions:**
1. `habits.is_finished` becomes true and `finished` is timestamped.
2. The habit leaves the active list. The progress page no longer lists finished habits
   (D12). The profile 'Your habits' panel still lists the habit with the user's other habits.
3. An attached reminder is deleted, and no further notifications fire for it.
4. The habit stays finished across a restart.

**Currently fails for any habit with a reminder.** The reminders rule in `firestore.rules` denies
reminder deletes, and the unguarded delete at `goal_habit_list_item_model.dart:60` aborts the
action block before `is_finished` is ever written — so the habit reappears every session (#14).

**Data:** `habits`, `reminders`

---

## J6 — Groups: browse, join, participate

**Actor:** signed-in user · **Status:** UNVERIFIED

**Steps:** `/groupsPage` → browse or search → join a group → view members → complete a group
check-in.

**Assertions:**
1. Joining creates one `group_member_state` document with `member` as a reference and the correct
   status.
2. The group appears in the user's list immediately after joining.
3. Member count reflects live membership and excludes deleted accounts.
4. A group check-in updates `group_member_state.recent_checkin` and appears in the group feed.
5. Searching a group by name returns it.
6. Joining creates **at most one** reminder for that user and group, and repeated check-ins create
   no additional ones.

**Assertion 5 cannot pass today** — `add_search_terms_for_groups.js` throws a ReferenceError on
every group creation, so `search_terms` has never been populated (#22).

**Assertion 6 cannot pass today** — the onUpdate trigger clones a reminder on every membership
update, and membership updates on every check-in (#12).

**Data:** `groups`, `group_member_state`, `user_group_search`, `reminders`, `checkins`

---

## J7 — Group chat

**Actor:** signed-in group member · **Status:** UNVERIFIED

**Steps:** `/groupsPage` → `/chat2Main` → send a message → react → open an image → invite users.

**Assertions:**
1. A sent message creates one `chat_messages` document with `chat`, `user`, `timestamp`, and text.
2. It appears for other members without a manual refresh.
3. Reactions attach to the correct message and are attributed to the reacting user.
4. `last_message_seen_by` updates once per viewer — not repeatedly, and not for chats the user has
   left.
5. Leaving a chat detaches its listener; no further writes occur from that screen.

**Assertions 4 and 5 are at risk** — the listener at `chat_thread_component_widget.dart:110` is
created inside `build()` and never cancelled, and its callback writes with no `mounted` guard (#15).

**Data:** `chats`, `chat_messages`, `reactions`

---

## J8 — Report a message

**Actor:** signed-in user · **Status:** BROKEN (#17)

**Steps:** open a message → long-press → Report → choose a reason (or Other, with free text) →
submit.

**Assertions:**
1. Reporting in a **group** chat creates a `flags` document and notifies the group's leaders.
2. Reporting in a **direct** message creates a `flags` document and routes to the moderation path
   without crashing.
3. Choosing "Other" stores the **typed text** as the reason.
4. No report routes to a hardcoded individual account.

**All four fail today.** DM reports throw on a null `chat.group`; the branch at line 336 is
inverted so group reports skip leaders; "Other" stores `hasFocus.toString()`; and everything routes
to a hardcoded UID in `app_state.dart:183` (#17).

Both app stores require working content moderation for user-generated content.

**Data:** `flags`, `chat_messages`

---

## J9 — Progress and streaks

**Actor:** signed-in user · **Status:** UNVERIFIED

**Steps:** `/progressPage` → view calendar → view chart → change month.

**Assertions:**
1. Each day with activity shows a marker.
2. A day containing **both** a habit completion and a check-in shows both, not one.
3. The chart reflects the last six weeks of real data.
4. Changing month does not refetch the entire activity history.

**Assertions 2 and 4 fail today** — the event map keys on exact timestamp so same-day entries
overwrite each other, and the query is unbounded and all-time (#21).

**Data:** `user_activity`, `checkins`, `habits`

---

## J10 — Profile and privacy settings

**Actor:** signed-in user · **Status:** UNVERIFIED

**Steps:** `/profilePage` → edit details → toggle per-field visibility → view own public preview →
view another member's profile.

**Assertions:**
1. Edits persist to `users/{uid}` and survive a restart.
2. Setting a field to private hides it from **other users**, enforced server-side — not merely
   hidden in the UI.
3. Viewing another member's profile shows **their** values for every field.
4. Height displays consistently between the settings screen and the public preview.

**Assertion 2 fails today** — the `*Public` flags appear nowhere in `firestore.rules`; they are
client-side decoration, and every user document is readable by any signed-in user (#1).

**Assertion 3 fails for age** — the tag renders the **viewer's** birthday (#20).

**Assertion 4 fails** — settings shows the dead `height` int, always 0, while the preview shows
`height_feet`/`height_inch` (#24).

**Data:** `users`

---

## J11 — Reminders and notifications

**Actor:** signed-in user with a reminder · **Status:** BROKEN (#10, #12)

**Steps:** set a reminder time and days on a habit → wait for the scheduled time → receive a push →
tap it.

**Assertions:**
1. A reminder fires at the chosen local time, on the chosen local days.
2. It fires **once** per occurrence, not multiple times.
3. Tapping the notification deep-links to the relevant screen with its parameters intact.
4. Editing the time moves subsequent notifications.
5. Finishing the habit stops them.
6. Day-1-through-7 onboarding notifications arrive on their intended days.

**Assertion 1 fails** — the day-of-week check uses UTC, so evening reminders across the Americas
are skipped entirely (#10). **Assertion 2 is at risk** once #10 is fixed, because duplicate
reminders have been accumulating (#12). **Assertion 3 fails** — the deep link is sent as a
top-level FCM key the handler does not read (#9). **Assertion 4 fails** — rules deny reminder
writes (#14). **Assertion 6 fails** — every drip notification fails FCM validation (#11).

**Data:** `reminders`, `ff_user_push_notifications`, `fcm_tokens`

---

## J12 — Delete account

**Actor:** signed-in user · **Status:** BROKEN (#7)

**Steps:** `/profilePage` → Delete Account → confirm.

**Assertions:**
1. The confirmation states what will be deleted, and that statement is accurate.
2. After deletion, no document referencing that user remains in `users`, `habits`, `checkins`,
   `goals`, `group_member_state`, `chat_messages`, `reminders`, `user_group_search`, or
   `users/{uid}/user_activity`.
3. Uploaded files under the user's Storage prefix are removed.
4. The Firebase Auth account is deleted; the credentials no longer sign in.
5. The user disappears from group member lists and counts.
6. No further push notifications are delivered to that user's devices.

**Every assertion fails.** `delete_all_user_data.js` references an undefined `db`, and its catch
swallows the ReferenceError and reports success — nothing has ever been deleted (#7).

This is the highest-priority journey to fix: **both app stores require working in-app account
deletion**, so this blocks release on Google Play and the App Store independently of any privacy
regulation.

**Data:** all collections, Firebase Auth, Cloud Storage

---

## J13 — Daily practice

**Actor:** signed-in learner on the phone or the web · **Status:** UNVERIFIED (rewritten 2026-11-30
for `docs/plans/2026-11-30-learning-mastery-build.md`)

**Preconditions:** course material loaded on the account. Studied lessons set (the first launch
default runs from `kSeedFirstWordLesson` to `kSeedLastWordLesson` for words and from
`kSeedFirstGrammarLesson` to `kSeedLastGrammarLesson` for grammar, in `seed.dart`). A goal with
open small goals.

The numbers below live in code, not here: the daily practice size, the new items per practice and
per day, the studied-word places and the break threshold in `plan_builder.dart`, the credits per
format in `attempt.dart` (`kFormatCreditsNeeded`), the check windows in `mastery_rule.dart`
(`kCheckWindows`) and the daily check cap in `check_scheduler.dart` (`kChecksPerDay`). The spec is
`docs/learning-and-mastery-pathways.md`.

**Steps:** launch → Today → the hero's Start → the cards: teach cards, then practice,
then surprise checks → the done card → back to the home.

**Assertions:**
1. The hero shows one card count, then parts that add up to it: new (one card each, two for
   an item not on a studied lesson: a teach card, then a pick), practice, surprise checks. The
   home shows no session dots.
2. New items come first, at most `kNewPerLesson`. An item not on a studied lesson opens with a
   teach card (picture, meaning, audio, Speak, and for a pattern its grammar point), then a pick
   of the same item.
3. Practice follows: goal items from studied lessons, then taught goal items, plus up to
   `kStudiedWordPlaces` studied words that no goal uses, each labeled with its lesson.
4. Surprise checks close the practice, at most `kChecksPerDay`. They look like any card with a
   small label. No check date shows anywhere.
5. A right answer without help earns one credit in its format, at most once per format a day.
   Hint, "Look at lesson N" and reveal earn nothing and are not a miss. A wrong answer gets one
   more try, then returns later in the session, at most `kMaxReturns` times.
6. A say card that hears nothing, or hears what it cannot check, is unscored, never wrong.
7. The end card leads with the goal line, then shows "Words +N today", the count waiting for a
   surprise check, the items mastered today, one level-up line when a core skill crossed a level,
   and the day's counts. Back on the home, the done
   card says "Done. Close the app." (`kDoneCloseApp`) and what the practice moved on the goal
   (`movedLine` in `tonight_card.dart`), and no check date shows.
8. A launch after `kReturnModeDaysMissed` or more missed days shows the Welcome back card on
   Today, in place of the Tonight card, with New paused.

**Data:** the JP event log (`jp_events`), the day plan (`jp_days`), course material on the
account.

**Covered by:** `test/daily_practice_test.dart`, `test/session_widget_test.dart`,
`test/probe_widgets_test.dart`, `test/quiet_room_today_tonight_test.dart`,
`test/speech_service_test.dart`, `test/welcome_back_test.dart`,
`test/today_welcome_back_test.dart`.

---

## J14 — Extra practice

**Actor:** signed-in learner · **Status:** UNVERIFIED

**Preconditions:** today's daily practice is done.

**Steps:** the home → the Extra practice card → Start extra practice → the cards → the done card →
the home.

**Assertions:**
1. The Extra practice card (`kExtraPractice` in `tonight_card.dart`) appears only after daily
   practice.
2. It has new and practice cards, never a surprise check.
3. Each card trains a format the item has not earned today. Right answers earn credit.
4. New items in extra practice count toward the day's cap of new items (`kNewPerDay`, or
   `kNewPerDayFinished` when the previous day's practice was finished, in `plan_builder.dart`).
5. When every format is earned today, the card says nothing is left to practice
   (`kExtraPracticeEmpty`).

**Covered by:** `test/daily_practice_test.dart`, `test/quiet_room_today_tonight_test.dart`.

---

## J15 — Studied sheets in Library > Lessons

**Actor:** signed-in learner · **Status:** UNVERIFIED

**Steps:** Library → Lessons → a sheet → Studied switch → read the preview line → Confirm →
the next daily practice.

**Assertions:**
1. Every course sheet in Library > Lessons shows one Studied switch, for its word list and its
   grammar together.
2. A tap on the switch opens a confirm. Its preview line says what the change moves, for
   example "3 goal words move from new to practice".
3. Nothing is written until Confirm. Cancel leaves the switch and the study record as they were.
4. After Confirm, the notice under the switch says what moved.
5. The next daily practice treats items on an unmarked sheet as new, with a teach card first.
6. Words and Grammar on the goal show Mastered and studied, out of everything on the sheets.
   Marking a sheet changes studied, never Mastered.
7. A change on one device shows on the other after sync. The later change wins.

**Covered by:** `test/library_tree_test.dart`, `test/studied_test.dart`,
`test/core_skills_test.dart`.

---

## J16 — Set a small goal

**Actor:** signed-in learner with a big goal · **Status:** UNVERIFIED

**Steps:** the goal → New small goal → four steps: pick the can-do (a recommended goal or
"Write my own", then the tools, can-do and key phrase), why (borrowed from the big goal), done
looks like (3 drafted "Did I" questions), plan (end date, milestone, suggested if-then) → summary
card → Save → the goal's Little tree.

**Assertions:**
1. The recommended choices stay within the number the spec sets
   (`docs/learning-and-mastery-pathways.md`, "Setting a small goal"), each framed as something
   to gain.
2. The tools list (words and grammar) shows before the can-do sentence.
3. The key phrase, the yes or no success questions (spec, "Success questions"), end date and
   milestone date are required. The if-then is one tap to skip.
4. The pace line shows the math, and warns when open goals need more than the daily new limit.
5. From "Have an exam?", the exam date becomes the end date.
6. The new skill appears on the Little tree as growing, and its new items enter the next daily practice.

**Covered by:** `test/goal_setup_test.dart`, `test/goal_tree_test.dart`.

---

## J17 — "I did it"

**Actor:** signed-in learner · **Status:** UNVERIFIED

**Preconditions:** a small goal with nothing left in Learning.

**Steps:** the milestone reminder or the ready card → "I did it" → success questions → help →
How much English → one feeling word → the celebration → the goal's Little tree.

**Assertions:**
1. "I did it" opens only when nothing in the small goal is in Learning. Items waiting for a
   surprise check do not block it.
2. Every answer takes one tap. "Not yet" and "A lot" never block completion.
3. The celebration quotes the learner's key phrase.
4. The English answer joins the trend on the big goal. It is never a pass mark.
5. The Little tree counts one more skill done, and a skill gated on it opens.
6. The day before the milestone, a reminder shows the key phrase. On the day, the app asks "Did
   it happen?".

**Covered by:** `test/self_assessment_test.dart`, `test/goal_tree_test.dart`.

---

## J18 — Course material offline

**Actor:** signed-in learner on the phone · **Status:** UNVERIFIED

**Steps:** first launch on a network → the course loads → airplane mode → close and reopen →
Library > Lessons and a lesson.

**Assertions:**
1. An account's own course loads from the account, not from the app bundle.
2. With no network, word lists, grammar lessons and pictures still show.
3. Another account cannot read this account's course files.

**Covered by:** `test/lesson_catalog_test.dart`, `firebase/rules-tests/course_rules.test.js`.
Assertion 2 needs the phone (test plan section 6).

---

## J19 — Study tasks from Today, in one shell

**Actor:** signed-in learner · **Status:** UNVERIFIED (added 2026-12-25 for
`docs/plans/2026-12-19-navigation-and-journeys.md`)

**Preconditions:** signed in and onboarded, on Today, with at least one sheet lesson.

**Steps:** from Today, walk each study task in the plan's Ranked paths table: daily practice, the
suggested lesson, another lesson, a lesson's parts, word or pattern search, Discuss with Mari,
a lesson's due items, an item's Practice now, a topic, the main goal's Little tree and a drill.

**Assertions:**
1. Each task takes at most its target taps from the Ranked paths table. Only a search adds typing.
2. Every Japanese study screen is reached inside the shell. The bar shows Today, Goals, Library,
   Progress and You, and a tab switch goes through `goToQuietRoomTab`, so it never grows the back
   stack.
3. Every lesson pill on a goal's Little tree, every row in Library's Lessons, and Today's All
   parts open the one sheet lesson page.
4. The Study record opens only from Progress. Devices and Sign out sit only on You.
5. No screen or route of the old Japanese home is reachable.

The routes live in `lib/flutter_flow/nav/nav.dart`. This journey copies none of them.

**Covered by:** `test/journey_taps_test.dart`, `test/lesson_rows_open_page_test.dart`,
`test/profile_page_trim_test.dart`. A phone walk of the same ranks is a deferred check for Mark.

---

## Coverage summary

Nineteen journeys. J13 to J18 follow the Learning and Mastery build plan, and J19 follows the
navigation and journeys plan. **Six are known broken** (J4, J5, J8, J10, J11, J12) and the
remaining thirteen are unverified. J6, J7, and J9 each contain individual assertions that already
fail. The Japanese journeys (J13 to J19) keep the study record on the device and sync it to the
account (`jp_events`, `jp_days`).

Reading down the list, the pattern is that **the create paths mostly work and the lifecycle paths
do not** — creating habits, check-ins, groups, and messages is intact, while finishing, editing,
reporting, and deleting are broken. That is consistent with how the app was built: the happy path
was exercised during development, and the exits were not.

## Suggested implementation order

1. **J12** — store-blocking, and the emulator tests double as the fix's acceptance criteria
2. **J5 and J11** — the reminder and rules cluster, which share one rules deployment
3. **J1, J2, J3** — the acquisition path, cheapest to automate and the base for every other journey
4. **J8** — store-required moderation
5. The remainder as their issues are picked up
