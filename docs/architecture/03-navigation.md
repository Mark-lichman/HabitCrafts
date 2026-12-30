# 03 — Navigation

GoRouter, configured in [`lib/flutter_flow/nav/nav.dart`](../../lib/flutter_flow/nav/nav.dart).
That file is the one list of routes. This page names no route count, because a copied count goes
stale as soon as a route is added or deleted. Read the `routes:` list in `nav.dart` for the
current set.

## The app shell

A signed-in learner lives in one shell: a bottom bar with five tabs, in this order.

| Tab | Route name | Screen |
|---|---|---|
| Today | `homePage` | the signed-in home (`QuietRoomTodayWidget`, behind the start gate) |
| Goals | `quietRoomGoalTree` | the Big tree (`NorthStarTreeWidget`), in every case; a tap on a goal opens its Little tree |
| Library | `libraryPage` | the Quiet Room Library, with its Lessons, Search and Resources chips; it opens on Lessons |
| Progress | `quietRoomGoals` | the quest log, which holds the only Study record link |
| You | `quietRoomYou` | the You page: account, Devices and Sign out |

The bar is [`lib/quiet_room/quiet_room_nav_bar.dart`](../../lib/quiet_room/quiet_room_nav_bar.dart).
Every tab switches with `goToQuietRoomTab`, never with a push. It first pops each screen that
`Navigator.push` put over the router's page, then calls `goNamed`. So a tab switch never grows the
back stack, and a tab under a pushed screen is never a dead tap.

```mermaid
flowchart TD
    ROOT["/ and /homePage<br/>start gate"]
    ROOT -->|"signed out"| LOGIN["Quiet Room login"]
    ROOT -->|"signed in, not onboarded"| ONBOARD["/onboarding<br/>What will you study?"]
    ROOT -->|"signed in"| TODAY
    LOGIN --> ROOT
    ONBOARD -->|"first practice session"| TODAY

    subgraph bar["The bar: goToQuietRoomTab"]
        TODAY["Today"]
        GOALS["Goals"]
        LIB["Library"]
        PROG["Progress"]
        YOU["You"]
    end

    TODAY -->|"Start or Resume"| PRACTICE["daily practice session"]
    TODAY -->|"Start lesson"| SESSION["lesson session"]
    TODAY -->|"All parts"| LPAGE["sheet lesson page"]
    TODAY -->|"Little tree card"| GOALSCREENS
    TODAY -->|"tools row"| TOOLS["drills, Discuss with Mari"]
    LIB -->|"Lessons chip: each sheet and its lessons"| LPAGE
    LIB -->|"Add a sheet: which goal, then the upload"| UPLOAD["sheet upload"]
    LIB -->|"Search chip"| ITEM["item page, topic page"]
    LPAGE -->|"Grammar, Words, Speak, Review these"| PARTS["lesson parts"]
    PROG --> RECORD["Study record"]
    GOALS --> GOALSCREENS["Big tree, a goal's Little tree, skill, I did it"]
    YOU --> PROFILE["profile page"]
```

The diagram shows the shape of the shell, not every route. Habit and community screens from the
original app (groups, chat, habits, the profile page) stay registered in `nav.dart` beside the
Quiet Room screens.

## The start gate

`/`, `/homePage` and the error route all build `_startScreen` in `nav.dart`. Signed out, it shows
the Quiet Room login, because Today has no account to read. Signed in, it shows Today behind the
`OnboardingGate`, which sends an account to `/onboarding` until its onboarding is done. The
onboarding is one screen: What will you study?, then the first practice session, then Today.

## No route sets requireAuth

The mechanism exists and is correct. `FFRoute` takes a `requireAuth` flag, and the `redirect` in
`FFRoute.toRoute` ([nav.dart](../../lib/flutter_flow/nav/nav.dart)) implements the guard properly
— it redirects to `/initialPage` and remembers where the user was headed so they land there after
signing in.

**It is never switched on.** `requireAuth: true` appears nowhere in `nav.dart`. Every route uses
the default, `this.requireAuth = false`.

The start gate covers a learner who opens the app at `/` or `/homePage` and taps through. It does
not cover anyone who arrives at another path directly. On web, where routes are URLs and
`usePathUrlStrategy()` is enabled, `/quietRoomYou` is simply a link. Deep links on mobile behave
the same way.

What each screen shows to a signed-out visitor depends on how it handles a null user. That is
incidental behaviour, not a security boundary. The data
itself is protected only by Firestore rules, which require a real sign-in to read a user document
and refuse an anonymous Firebase user (issue #1).

Fixing this is mechanical: add `requireAuth: true` to each route in `nav.dart` that only a
signed-in user should reach. It is worth doing regardless of the rules work, because the two
defend different things — rules protect the data, the router protects the experience.

## Retired routes stay deleted

The app is not live, so a retired screen and its route are deleted with no redirect. The old
Japanese home, the numbered lessons path and the standalone topic search, welcome back and seed
confirm routes are gone. Their jobs moved into the shell: Welcome back shows on Today's card,
search lives in Library's Search chip, and every lesson row opens the one sheet lesson page.

## The orphaned trial screen

`/freeTrialScreen` is registered and reachable by URL, but **nothing in the app navigates to it**.
The only references are its route registration and its export in `index.dart`.

It is a 675-line screen whose entire copy is "Try 7 Days for Free", and there is no billing
integration anywhere in the project. Treat it as dead code pending a decision, not as a feature.

## Structural notes

Every route sits at the top level of the `routes:` list, with no `ShellRoute`. The shell is a
shared widget, not a nested navigator: each tab's screen draws `QuietRoomNavBar` itself and
passes its own tab as `current`. A screen that belongs to no tab passes none, so every tab takes
a tap.

Some screens open with `Navigator.push` and have no route, such as a goal's tree opened from All
goals. That is why `goToQuietRoomTab` pops before it goes.

The chat module's components `chat2Main`, `chat2Details`, `chat2InviteUsers` and `imageDetails`
are pages registered here while living in `lib/chat_groupwbubbles/` rather than
`components/pages/`. Route registration and file location disagree; the router is authoritative.

A hand edit to `nav.dart` keeps its row in [adopted-files.md](adopted-files.md) true.
