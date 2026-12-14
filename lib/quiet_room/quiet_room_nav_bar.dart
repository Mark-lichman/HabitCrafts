// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The shared Quiet Room nav bar (plan 2026-12-06 design update, Task 1, D1 and D3). One bar,
// five tabs, on every main screen:
//   * Today: the signed-in home, served at `homePage` (nav.dart has no `quietRoomToday` route);
//   * Goals: `/quietRoomGoalTree` with no goal named, which builds the north star tree
//     (north_star_tree_widget.dart, plan 2026-12-11 onboarding, Task 10) when any goal
//     supports another, else the main goal's tree;
//   * Library: the Quiet Room Library, served at `libraryPage` (nav.dart registers no
//     `/quietRoomLibrary` route; `libraryPage` builds QuietRoomLibraryWidget);
//   * Progress: the quest log, `/quietRoomGoals`, which carries the Study record link;
//   * You: the You page (`quietRoomYou`, Task 2).
//
// A tab switches with `goNamed`, not `pushNamed`, so moving between tabs never grows the back
// stack. The current tab does nothing when tapped. A screen that belongs to no tab passes no
// current tab, so every tab takes a tap: a goal's tree for a goal that is not the main goal is
// not the Goals tab, and its Goals tab opens the Goals tab's tree: the north star tree, or the
// main goal's tree (design update Phase 1 ruling, Task 6; onboarding plan Task 10).
//
// A screen opened with `Navigator.push` (a goal's tree from All goals, All goals from the tree)
// sits over the router's page as a route with no page. The router does not know that route, so
// `goNamed` to the location under it changes nothing. A tab tap therefore first pops every such
// route, then goes to the tab's route.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '/flutter_flow/quiet_room.dart';

/// The You page's route name (Task 2 registers the route).
const String kQuietRoomYouRoute = 'quietRoomYou';

/// The five tabs, in bar order.
enum QuietRoomTab {
  today('Today', Icons.home_outlined, 'homePage'),
  goals('Goals', Icons.flag_outlined, 'quietRoomGoalTree'),
  library('Library', Icons.menu_book_outlined, 'libraryPage'),
  progress('Progress', Icons.bar_chart_outlined, 'quietRoomGoals'),
  you('You', Icons.person_outline, kQuietRoomYouRoute);

  const QuietRoomTab(this.label, this.icon, this.routeName);

  final String label;
  final IconData icon;

  /// The route name the tab goes to.
  final String routeName;
}

/// Switches to [tab] from any screen that shows the bar.
///
/// Pops the routes that `Navigator.push` put over the router's page, then goes to the tab's
/// route. Without the pop, a tab for the location under a pushed screen is a dead tap: go_router
/// skips a `go` to the location it already holds, and the pushed screen stays on top.
void goToQuietRoomTab(BuildContext context, QuietRoomTab tab) {
  final router = GoRouter.of(context);
  Navigator.of(context).popUntil((route) => route.settings is Page);
  router.goNamed(tab.routeName);
}

/// The shared bottom nav bar. [current] is the tab the screen belongs to, or null for a screen
/// that belongs to no tab.
class QuietRoomNavBar extends StatelessWidget {
  const QuietRoomNavBar({super.key, required this.current});

  final QuietRoomTab? current;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Material(
      color: t.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.border, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
                child: Row(
                  children: [
                    for (final tab in QuietRoomTab.values)
                      Expanded(child: _item(context, t, tab)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, QuietRoomTokens t, QuietRoomTab tab) {
    final active = tab == current;
    final c = active ? t.ink : t.inkMuted;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        key: ValueKey('nav-${tab.name}'),
        onTap: active ? null : () => goToQuietRoomTab(context, tab),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(tab.icon, size: 20, color: c),
              const SizedBox(height: 3),
              Text(tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.schibstedGrotesk(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: c)),
            ],
          ),
        ),
      ),
    );
  }
}

/// [child] with the shared nav bar under it, for a screen that builds its own scaffold.
/// [current] null marks no tab current.
class QuietRoomNavFrame extends StatelessWidget {
  const QuietRoomNavFrame(
      {super.key, required this.current, required this.child});

  final QuietRoomTab? current;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: QuietRoomTokens.of(context).canvas,
        body: child,
        bottomNavigationBar: QuietRoomNavBar(current: current),
      );
}
