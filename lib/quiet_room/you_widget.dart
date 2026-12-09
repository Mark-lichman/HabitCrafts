// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The You page (plan 2026-12-06 design update, Task 2, D3): the nav bar's You tab, at
// `/quietRoomYou`. It shows the account name and four rows:
//   * Devices: the signed-in devices page (devices_page_widget.dart);
//   * Study record: `/quietRoomStudyRecord` (mastery_debug_widget.dart);
//   * Sign out;
//   * Account and community: the old profile page, which keeps every setting this page lacks.
// It shows the shared Quiet Room nav bar ([QuietRoomNavBar]) with You current.
//
// Sign out (D7, PIN-7) runs the old profile page's calls in the same order, with the same
// dialogs: the "Logout?" confirm, then `JpSyncHost.instance.signOut` (the last sync, with the
// unsynced and store-unavailable dialogs), then the router's auth-event guard, then
// `authManager.signOut`, then the initial page. It is never a second sign-out path:
// test/you_page_test.dart checks that the profile page still runs the same order.

import 'package:flutter/material.dart';

import '/auth/firebase_auth/auth_util.dart';
import '/components/pages/devices_page/devices_page_widget.dart'
    show DevicesPageWidget;
import '/components/pages/initial_page/initial_page_widget.dart'
    show InitialPageWidget;
import '/components/pages/profile_page/profile_page_widget.dart'
    show ProfilePageWidget;
import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/jp_sync_host_service.dart'
    show JpSyncHost, confirmStoreUnavailableSignOut, confirmUnsyncedSignOut;
import '/components/pages/quiet_room_mastery/mastery_debug_widget.dart'
    show MasteryDebugWidget;
import '/flutter_flow/nav/nav.dart';
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_nav_bar.dart';

/// The page title.
const String kYouTitle = 'You';

/// The row labels.
const String kYouDevices = 'Devices';
const String kYouStudyRecord = 'Study record';
const String kYouSignOut = 'Sign out';
const String kYouAccount = 'Account and community';

/// The sign-out confirm, word for word the old profile page's.
const String kLogOutTitle = 'Logout?';
const String kLogOutBody = 'Are you sure you\'d like to logout?';

/// The host's last sync before sign-out: the shape of [JpSyncHost.signOut].
typedef HostSignOut = Future<bool> Function(
    {Future<bool> Function()? signOutAnyway,
    Future<bool> Function()? signOutWithoutStore});

/// The two calls sign out makes. A test passes fakes; the app uses [YouSignOutCalls.app].
class YouSignOutCalls {
  const YouSignOutCalls({required this.hostSignOut, required this.authSignOut});

  /// The app's calls: `JpSyncHost.instance.signOut`, then `authManager.signOut`.
  YouSignOutCalls.app()
      : hostSignOut = JpSyncHost.instance.signOut,
        authSignOut = (() async => authManager.signOut());

  final HostSignOut hostSignOut;
  final Future<void> Function() authSignOut;
}

/// Asks whether to sign out, with the old profile page's dialog. True means Confirm.
Future<bool> confirmLogOut(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(kLogOutTitle),
        content: const Text(kLogOutBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm')),
        ],
      ),
    ) ??
    false;

/// The You page.
class YouWidget extends StatefulWidget {
  const YouWidget({super.key, this.accountName, this.signOutCalls});

  static String routeName = kQuietRoomYouRoute;
  static String routePath = '/quietRoomYou';

  /// Null reads the signed-in account's name, or its email when it has no name.
  final String? accountName;

  /// Null uses the app's calls ([YouSignOutCalls.app]).
  final YouSignOutCalls? signOutCalls;

  @override
  State<YouWidget> createState() => _YouWidgetState();
}

class _YouWidgetState extends State<YouWidget> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    final confirmed = await confirmLogOut(context);
    if (!confirmed || !mounted) return;
    _signingOut = true;
    try {
      await _runSignOut(widget.signOutCalls ?? YouSignOutCalls.app());
    } finally {
      _signingOut = false;
    }
  }

  /// The old profile page's steps after its confirm, in its order.
  Future<void> _runSignOut(YouSignOutCalls calls) async {
    // Push the answers not yet synced, then wipe this browser's study record. A failed push
    // asks wait or sign out anyway (ruling a). A web store that will not open asks stay or
    // sign out anyway (ruling c).
    final mayLeave = await calls.hostSignOut(
        signOutAnyway: () => confirmUnsyncedSignOut(context),
        signOutWithoutStore: () => confirmStoreUnavailableSignOut(context));
    if (!mayLeave) return;
    // The store is wiped and the host has no uid now, so the auth sign-out runs even if the
    // user left this page. Only the router calls need a mounted context.
    final router = mounted ? GoRouter.of(context) : null;
    router?.prepareAuthEvent();
    await calls.authSignOut();
    if (!mounted) return;
    router?.clearRedirectLocation();
    context.goNamedAuth(InitialPageWidget.routeName, mounted);
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final given = widget.accountName;
    return QuietRoomNavFrame(
      current: QuietRoomTab.you,
      child: QrStudyScaffold(
        showBack: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          children: [
            Text(kYouTitle, style: qrTitle(t, size: 28)),
            given != null
                ? _name(t, given)
                : AuthUserStreamWidget(
                    builder: (_) => _name(
                        t,
                        currentUserDisplayName.isNotEmpty
                            ? currentUserDisplayName
                            : currentUserEmail)),
            const SizedBox(height: 18),
            _row(t, 'you-devices', Icons.devices_outlined, kYouDevices,
                () => context.pushNamed(DevicesPageWidget.routeName)),
            _row(
                t,
                'you-study-record',
                Icons.history_edu_outlined,
                kYouStudyRecord,
                () => context.pushNamed(MasteryDebugWidget.routeName)),
            _row(t, 'you-account', Icons.people_outline, kYouAccount,
                () => context.pushNamed(ProfilePageWidget.routeName)),
            _row(t, 'you-sign-out', Icons.logout, kYouSignOut, _signOut,
                arrow: false),
          ],
        ),
      ),
    );
  }

  Widget _name(QuietRoomTokens t, String name) => name.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(name,
              key: const ValueKey('you-name'),
              style: qrText(t,
                  size: 16, weight: FontWeight.w600, color: t.inkStrong)),
        );

  Widget _row(QuietRoomTokens t, String key, IconData icon, String label,
          VoidCallback onTap,
          {bool arrow = true}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: QrCard(
          key: ValueKey(key),
          onTap: onTap,
          child: Row(children: [
            Icon(icon, size: 20, color: t.inkMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: qrText(t,
                      size: 15.5, weight: FontWeight.w500, color: t.inkStrong)),
            ),
            if (arrow) Icon(Icons.chevron_right, size: 20, color: t.inkMuted),
          ]),
        ),
      );
}
