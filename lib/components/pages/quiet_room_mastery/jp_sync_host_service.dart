// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The file name must not end in `host.dart`. The plan names it `jp_sync_host.dart`, but the
// Flutter web test server serves its own test runner for any URL that contains
// `host.dart.js` (flutter_tools `flutter_web_platform.dart`). A library compiled to
// `jp_sync_host.dart.js` then never loads, and every Chrome test that reaches it hangs.
//
// The sync host (plan 2026-11-19, Task 6, D8, PIN-8, End state 7): it decides when the study
// record syncs and when this browser forgets it.
//
//   * A non-anonymous sign-in runs one sync (`JpSync.run`, jp_sync.dart). So does each app
//     resume while that user stays signed in. An anonymous user, or nobody, never syncs: the
//     host opens no remote for them.
//   * The same user reported again (a token refresh) starts nothing new.
//   * Sign-out from the You page ([JpSyncHost.signOut]) first runs a last sync, so the
//     answers this device has not pushed yet reach the account, then on the web wipes the
//     store. If that last sync fails and answers are still unpushed, sign-out stops and asks
//     the user to wait or sign out anyway (operator ruling a, Checkpoint 2026-11-20). Nothing
//     is wiped without "sign out anyway". If the web study store will not open at sign-out,
//     the host asks to stay signed in or sign out anyway (ruling c, Checkpoint 2026-11-21).
//     "Sign out anyway" leaves the record in this browser until the next sign-in, which wipes
//     it as another account's record. The wipe is the store's own (`JpStoreWeb.wipe`), which
//     also clears the sync cursor and the replay flag, so the next sign-in pulls the whole
//     record. It keeps the device id and the migration flags. The host also removes the
//     browser's `jp.` SharedPreferences keys, so no study data of the last account stays in
//     this browser.
//   * Losing the user from the auth stream without Log Out (a revoked session, another tab's
//     sign-out) runs no last sync. On the web it wipes a record with no unsynced answer. A
//     record with unsynced answers stays (ruling d, Checkpoint 2026-11-21): the same account's
//     next sign-in pushes them, and another account's sign-in wipes them.
//   * Account delete from the profile page ([JpSyncHost.forget]) wipes the web store, unsynced
//     answers too: a deleted uid never signs in again, and the rules refuse its writes, so
//     nothing could push them. The phone keeps its record for the owner ask (ruling b).
//   * The store keeps the uid it syncs for ([kSyncOwnerMetaKey]). On the web, a record another
//     account left behind (a tab closed before sign-out) is wiped before the first sync, so it
//     never reaches the next account. A record with no owner yet (the phone's history before
//     sync) is claimed by the first signed-in account.
//   * The phone never wipes on sign-out. If another account signs in over a record with a
//     different owner (a deleted owner looks the same: its uid never signs in again), the
//     phone asks once ([JpSyncHost.askOwner], operator ruling b): keep the record local,
//     upload it to the new account, or start fresh. Then the new account syncs.
//       - keep local: the whole record stays on the phone as a study export under
//         [kKeptRecordMetaPrefix] plus the old owner's uid, and is never sent to the new
//         account. The working record and its day plans empty, so the new account's record
//         replays alone and receives no old plan. When the old owner signs in again on this
//         phone, the kept record joins the working one and syncs to the old owner (ruling a,
//         Checkpoint 2026-11-21). A later keep for the same owner joins the earlier kept
//         record and never replaces it. An empty record writes no export.
//       - upload: every event goes to the new account, the ones the old owner already holds
//         too, then the record is the new account's. The sync cursor (the old owner's server
//         time) is cleared, so the first pull reads the new account's whole record.
//       - start fresh: the working record and its day plans empty (ruling b, Checkpoint
//         2026-11-21), then the new account's record is pulled.
//     Keep local and start fresh also clear Today's habit, habit asked and tip seen flags
//     (operator ruling 2026-12-25), so each account is asked the habit once and sees the tip
//     once, as on the web.
//     The pick holds for the session, so a resume never asks again. The record becomes the new
//     account's only once the pick's work is done, so a pick the network cut short finishes on
//     the next resume. That retry repeats only the owner write, never the keep or the empty
//     step. No answer (the dialog never shown) changes nothing and syncs nothing until the
//     next sign-in.
//
//   * Live sync (plan 2026-12-09, Task 3, End state 3). While a non-anonymous user stays
//     signed in and the app is open, the host also listens: to the account's `jp_events` and
//     `jp_days` (`JpRemote.changes`, newer than the sync cursor, this device's own pushes
//     left out) and to this device's answers and side events (`JpStore.localWrites`). Each
//     change restarts one wait ([liveDebounce]); when the wait ends, one sync joins the step
//     queue below, so a burst of answers runs one sync. That sync is the resume's sync, so
//     every owner guard and ruling above applies to it unchanged. The listeners start after
//     the sign-in sync and again on a resume that finds them stopped. They stop when the call
//     arrives, so before any wipe: sign-out (a sign-out that stops restarts them), account
//     delete (never again for that uid) and an account switch. An anonymous user, or nobody,
//     never gets one. A host built with no [liveDebounce] never listens.
//
// Every step runs one at a time, in the order called, so a wipe never races a sync. A failed
// sync (offline, the rules refused) is reported to [JpSyncHost.onError] and never thrown: the
// phone keeps working offline (PIN-9), and the next sign-in or resume tries again.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/auth/base_auth_user_provider.dart';
import '/quiet_room/lessons/lesson_builder.dart' show replayLookup;
import '/quiet_room/report_caught.dart';
import '/quiet_room/study_habit.dart'
    show kStudyHabitAskedMetaKey, kStudyHabitMetaKey;
import '/quiet_room/tree/tree_term_info.dart' show kTreeTipSeenMetaKey;
import 'fsrs.dart';
import 'jp_remote.dart';
import 'jp_remote_firestore.dart';
import 'jp_store.dart';
import 'jp_store_memory.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'jp_sync.dart';
import 'scheduler.dart';
import 'study_export.dart' show decodeStudyExport, encodeStudyExport;
import 'studied.dart' show kStudiedFlag;

/// The store flag that holds the uid whose record the store syncs. The web wipe clears it.
const String kSyncOwnerMetaKey = 'sync.owner';

/// The store flag prefix of a record kept on the phone ("keep local"): the prefix plus the old
/// owner's uid holds that record as a study export (study_export.dart).
const String kKeptRecordMetaPrefix = 'sync.kept.';

/// How long the app's live sync waits after the last change, on this device or another,
/// before it runs one sync. Every change inside the wait restarts it.
const Duration kJpLiveSyncDebounce = Duration(seconds: 3);

/// The prefix of the browser's SharedPreferences study keys the web wipe removes.
const String kJpPrefsPrefix = 'jp.';

/// What the phone does with a record another account owns (operator ruling b).
enum JpOwnerChoice { keepLocal, upload, startFresh }

/// The unsynced sign-out dialog (operator ruling a).
const String kUnsyncedTitle = 'Some answers are not synced yet';
const String kUnsyncedBody =
    'This browser could not reach your account. If you sign out now, the answers it has not '
    'synced are lost.';
const String kUnsyncedWait = 'Wait';
const String kUnsyncedSignOutAnyway = 'Sign out anyway';

/// The store-unavailable sign-out dialog (operator ruling c, Checkpoint 2026-11-21). Its
/// "sign out anyway" button reuses [kUnsyncedSignOutAnyway].
const String kNoStoreTitle = 'Your study record could not be opened';
const String kNoStoreBody =
    'This browser could not open your study record, so it cannot remove it. If you sign out '
    'anyway, the record stays in this browser until the next sign-in. If another account '
    'signs in here, the record is removed then.';
const String kNoStoreStay = 'Stay signed in';

/// Asks whether to sign out when the web store will not open. True means "sign out anyway".
Future<bool> confirmStoreUnavailableSignOut(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text(kNoStoreTitle),
        content: const Text(kNoStoreBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(kNoStoreStay)),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(kUnsyncedSignOutAnyway)),
        ],
      ),
    ) ??
    false;

/// The other-account dialog (operator ruling b).
const String kOwnerTitle = 'This phone has another account\'s study record';
const String kOwnerBody =
    'The study record on this phone belongs to another account. Choose what to do with it. '
    'Start fresh removes it from this phone, and any answers it never synced to the other '
    'account are lost.';
const String kOwnerKeepLocal = 'Keep it on this phone';
const String kOwnerUpload = 'Upload it to this account';
const String kOwnerStartFresh = 'Start fresh';

/// Asks whether to sign out with answers still unsynced. True means "sign out anyway".
Future<bool> confirmUnsyncedSignOut(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text(kUnsyncedTitle),
        content: const Text(kUnsyncedBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(kUnsyncedWait)),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(kUnsyncedSignOutAnyway)),
        ],
      ),
    ) ??
    false;

/// Asks what to do with a record another account owns.
Future<JpOwnerChoice?> askOwnerChoice(BuildContext context) =>
    showDialog<JpOwnerChoice>(
      context: context,
      barrierDismissible: false,
      // The system back button would pop with null, which skips sync for the whole session
      // and tells the user nothing, so only a pick closes this dialog. The unsynced dialog
      // needs no such guard: its null answer maps to "Wait", the safe choice.
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text(kOwnerTitle),
          content: const Text(kOwnerBody),
          actions: [
            for (final (label, choice) in const [
              (kOwnerKeepLocal, JpOwnerChoice.keepLocal),
              (kOwnerUpload, JpOwnerChoice.upload),
              (kOwnerStartFresh, JpOwnerChoice.startFresh),
            ])
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext, choice),
                  child: Text(label)),
          ],
        ),
      ),
    );

/// Whether [log] holds anything to keep: an attempt, a seed, a side event, a note or a
/// Discuss mark. "Keep local" exports only such a record.
bool studyLogHoldsRecord(StudyLog log) =>
    log.attempts.isNotEmpty ||
    log.seeds.isNotEmpty ||
    log.events.isNotEmpty ||
    log.notes.isNotEmpty ||
    log.discuss.isNotEmpty;

/// The plain name the devices page shows for this device.
String jpDeviceName({bool isWeb = kIsWeb, TargetPlatform? platform}) {
  if (isWeb) return 'Web browser';
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.android => 'Android phone',
    TargetPlatform.iOS => 'iPhone',
    _ => 'This device',
  };
}

/// Removes every SharedPreferences key that starts with [kJpPrefsPrefix].
Future<void> clearJpPrefs() async {
  final prefs = await SharedPreferences.getInstance();
  for (final key in prefs.getKeys().toList()) {
    if (key.startsWith(kJpPrefsPrefix)) await prefs.remove(key);
  }
}

JpRemote _firestoreRemote(String uid) =>
    JpRemoteFirestore(firestore: FirebaseFirestore.instance, uid: uid);

/// The host's default [JpSyncHost.onError]: a handled failure, recorded through
/// [reportCaught] (S4).
void _reportSyncError(Object error, StackTrace stack) =>
    reportCaught(error, stack, reason: 'jp sync');

class JpSyncHost with WidgetsBindingObserver {
  JpSyncHost({
    Future<JpStore> Function()? openStore,
    JpRemote Function(String uid)? remoteFor,
    Future<ItemLookup> Function()? loadLookup,
    this.scheduler = const FsrsScheduler(),
    bool? isWeb,
    String? deviceName,
    DateTime Function()? clock,
    void Function(Object error, StackTrace stack)? onError,
    Future<void> Function()? clearPrefs,
    this.askOwner,
    this.liveDebounce,
  })  : _openStore = openStore ?? sharedJpStore,
        _remoteFor = remoteFor ?? _firestoreRemote,
        _loadLookup = loadLookup ?? replayLookup,
        isWeb = isWeb ?? kIsWeb,
        deviceName = deviceName ?? jpDeviceName(isWeb: isWeb ?? kIsWeb),
        _clock = clock,
        onError = onError ?? _reportSyncError,
        _clearPrefs = clearPrefs ?? clearJpPrefs;

  /// The app's host. main.dart feeds it the auth stream and app resumes and sets its
  /// [askOwner]; the You page calls its [signOut]. It syncs live ([kJpLiveSyncDebounce]).
  static final JpSyncHost instance =
      JpSyncHost(liveDebounce: kJpLiveSyncDebounce);

  final Future<JpStore> Function() _openStore;
  final JpRemote Function(String uid) _remoteFor;

  /// The lookup of each replay this host runs: the sync's replay, the kept-record join and
  /// the empty import. The app reads `replayLookup` (lesson_builder.dart), the course
  /// catalog and then the items of the learner's own ready sheets, so a replay never erases
  /// the mastery of an uploaded sheet. It throws when the course or the ready sheets do
  /// not read: the step fails before the sync starts, nothing is pushed or replayed, and
  /// the next sync tries again.
  final Future<ItemLookup> Function() _loadLookup;
  final Scheduler scheduler;

  /// Whether this is the web build: only the web wipes on sign-out.
  final bool isWeb;
  final String deviceName;
  final DateTime Function()? _clock;

  /// Where a failed step goes: [reportCaught] unless the caller passes its own. The host
  /// never throws one.
  final void Function(Object error, StackTrace stack) onError;
  final Future<void> Function() _clearPrefs;

  /// Asks the phone's user what to do with a record the old owner (the argument) holds. Null,
  /// or a null answer, means no pick: nothing changes and nothing syncs.
  Future<JpOwnerChoice?> Function(String previousOwner)? askOwner;

  /// The signed-in, non-anonymous uid; null when nobody is, or the user is anonymous.
  String? _uid;

  /// The pick made for the signed-in uid this session; null for none yet.
  JpOwnerChoice? _choice;

  /// Whether the signed-in uid was asked this session and gave no pick.
  bool _declined = false;

  /// Whether the pick's keep and empty steps ran this session. A pick cut short after them
  /// repeats only the owner write, so a retry never empties the new account's answers nor
  /// keeps them as the old owner's.
  bool _applied = false;

  /// The tail of the step chain.
  Future<void> _tail = Future.value();

  /// The live sync's wait after the last change; null means no live sync.
  final Duration? liveDebounce;

  /// The uid the live listeners run for; null while none run.
  String? _liveUid;

  /// Moves on at each stop, so a start or a wait begun before the stop does nothing after it.
  int _liveGen = 0;

  StreamSubscription<void>? _remoteSub;
  StreamSubscription<void>? _localSub;
  Timer? _liveTimer;

  /// The uid account delete forgot: no live listener runs for it again.
  String? _deleted;

  /// The uid the host syncs for now.
  String? get uid => _uid;

  /// The uid the live listeners run for; null while none run.
  String? get liveUid => _liveUid;

  /// Settles when every step queued so far has run.
  @visibleForTesting
  Future<void> get idle => _tail;

  /// Starts listening for app resumes.
  void attach() => WidgetsBinding.instance.addObserver(this);

  /// Stops listening for app resumes.
  void detach() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) resume();
  }

  /// The auth stream's latest user. A new non-anonymous user syncs. Losing a signed-in user
  /// wipes the web store unless it holds unsynced answers ([_lost]). Returns when the steps it
  /// queued finish.
  Future<void> userChanged(BaseAuthUser? user) {
    final id = user?.uid;
    final next = user != null && user.loggedIn && id != null && id.isNotEmpty
        ? id
        : null;
    if (next == _uid) return _tail;
    final previous = _uid;
    _stopLive();
    final gen = _liveGen;
    _setUid(next);
    _step(() async {
      if (previous != null && isWeb) await _lost(previous, await _openStore());
      if (next != null) await _sync(next, ask: true);
    });
    if (next != null) _step(() => _startLive(next, gen));
    return _tail;
  }

  /// The web lost [previous] without Log Out: a revoked session or another tab's sign-out.
  /// Account delete also reaches here, and [forget] then wipes what this step keeps. A record
  /// with no unsynced answer is wiped. One with unsynced answers stays
  /// (operator ruling d, Checkpoint 2026-11-21): the same account's next sign-in pushes them,
  /// and any other account's sign-in wipes them ([_sync]). A kept record with no owner yet
  /// takes [previous] as owner, so the next account cannot claim it.
  Future<void> _lost(String previous, JpStore store) async {
    if ((await store.unpushedEvents()).isEmpty) {
      await _wipe(store);
      return;
    }
    final owner = await store.meta(kSyncOwnerMetaKey);
    if (owner == null || owner.isEmpty) {
      await store.putMeta(kSyncOwnerMetaKey, previous);
    }
  }

  /// Account delete, called after the Auth user is deleted. On the web it wipes the store,
  /// unsynced answers too, because a deleted uid can never push them. The phone wipes nothing.
  /// A failed wipe is reported to [onError], like every step.
  /// The live listeners stop first, on the phone too, and never start again for this uid.
  Future<void> forget() {
    _deleted = _uid;
    _stopLive();
    if (!isWeb) return _tail;
    return _step(() async => _wipe(await _openStore()));
  }

  /// An app resume: syncs when a non-anonymous user is signed in, then starts the live
  /// listeners again when they stopped (a listener error, or a sign-out the user stopped).
  Future<void> resume() {
    final id = _uid;
    if (id == null) return _tail;
    _step(() => _sync(id, ask: false));
    if (_liveUid != id) {
      final gen = _liveGen;
      _step(() => _startLive(id, gen));
    }
    return _tail;
  }

  /// Sign-out, called before the auth sign-out: a last sync pushes what this device has not,
  /// then the web store is wiped. Returns whether the caller may sign out.
  ///
  /// On the web, a failed last sync that leaves answers unpushed calls [signOutAnyway]
  /// (operator ruling a). False, or no [signOutAnyway], stops sign-out: nothing is wiped and
  /// the user stays signed in here, so the next resume syncs again. The phone wipes nothing,
  /// so a failed last sync never stops it. A store that will not open is reported: the phone
  /// signs out anyway. The web cannot wipe, so it calls [signOutWithoutStore] (operator ruling
  /// c, Checkpoint 2026-11-21). True signs out and leaves the record in this browser until the
  /// next sign-in: the same account syncs it, another account's sign-in wipes it. False, or no
  /// [signOutWithoutStore], stops sign-out. A web store with no wipe stops sign-out.
  Future<bool> signOut(
      {Future<bool> Function()? signOutAnyway,
      Future<bool> Function()? signOutWithoutStore}) {
    final id = _uid;
    // The live listeners stop now, before the wipe. A sign-out that stops starts them again.
    _stopLive();
    final result = Completer<bool>();
    result.future.then((signedOut) {
      if (!signedOut && id != null && _uid == id) {
        final gen = _liveGen;
        _step(() => _startLive(id, gen));
      }
    });
    _step(() async {
      try {
        final JpStore store;
        try {
          store = await _openStore();
        } catch (e, s) {
          onError(e, s);
          if (!isWeb ||
              (signOutWithoutStore != null && await signOutWithoutStore())) {
            if (_uid == id) _setUid(null);
            result.complete(true);
          }
          return;
        }
        // The last sync runs unless another account owns the record. A record with no owner
        // yet (a sign-in sync that failed before it claimed the record) is claimable, as in
        // [_sync], so its unpushed answers still get the ruling (a) ask.
        if (id != null && _claimable(await store.meta(kSyncOwnerMetaKey), id)) {
          try {
            await _run(id, store);
          } catch (e, s) {
            onError(e, s);
            if (isWeb && (await store.unpushedEvents()).isNotEmpty) {
              final anyway = signOutAnyway != null && await signOutAnyway();
              if (!anyway) {
                result.complete(false);
                return;
              }
            }
          }
        }
        // The wipe runs before the uid clears: a wipe that throws stops sign-out, and the
        // user stays signed in here, so the next resume syncs again.
        if (isWeb) await _wipe(store);
        if (_uid == id) _setUid(null);
        result.complete(true);
      } finally {
        if (!result.isCompleted) result.complete(false);
      }
    });
    return result.future;
  }

  /// Whether [id] may sync a record whose store owner is [owner]: no owner yet, or [id] itself.
  static bool _claimable(String? owner, String id) =>
      owner == null || owner.isEmpty || owner == id;

  void _setUid(String? id) {
    _uid = id;
    _choice = null;
    _declined = false;
    _applied = false;
  }

  Future<void> _step(Future<void> Function() step) {
    final run = _tail.then((_) => step()).catchError(onError);
    _tail = run;
    return run;
  }

  /// One sync for [id], unless the user changed while it waited its turn. [ask] is true on a
  /// sign-in, the one time the phone may ask about another account's record.
  Future<void> _sync(String id, {required bool ask}) async {
    if (_uid != id) return;
    final store = await _openStore();
    final owner = await store.meta(kSyncOwnerMetaKey);
    if (owner != null && !_claimable(owner, id)) {
      if (isWeb) {
        await _wipe(store);
      } else if (!await _takeOver(id, owner, store, ask: ask)) {
        return;
      }
    }
    await _restoreKept(id, store);
    await _run(id, store);
  }

  /// Brings back the record kept on this phone for [id] ("keep local"), now that [id] owns the
  /// record again (operator ruling a, Checkpoint 2026-11-21). The kept record joins the working
  /// one, each event once, and replays. Its events the account lacks go out on the next push;
  /// the remote keeps the ones it holds as they are. The kept slot is then emptied. A restore
  /// cut short repeats on the next sync, and the join adds nothing twice. The join reads the
  /// working record on the store's write chain ([JpStore.mergeImport]), so no answer lands
  /// between that read and the write.
  Future<void> _restoreKept(String id, JpStore store) async {
    final key = kKeptRecordMetaPrefix + id;
    final kept = await store.meta(key);
    if (kept == null || kept.isEmpty) return;
    await store.mergeImport(
        decodeStudyExport(kept), await _loadLookup(), scheduler);
    await store.putMeta(key, '');
  }

  /// The phone's pick for a record [owner] holds, now signed in as [id]. Returns whether the
  /// record is now [id]'s and may sync.
  Future<bool> _takeOver(String id, String owner, JpStore store,
      {required bool ask}) async {
    var choice = _choice;
    if (choice == null) {
      if (_declined || !ask || askOwner == null) return false;
      choice = await askOwner!(owner);
      if (_uid != id) return false;
      if (choice == null) {
        _declined = true;
        return false;
      }
      _choice = choice;
    }
    switch (choice) {
      case JpOwnerChoice.upload:
        await _remoteFor(id).pushEvents(await store.allEvents());
        // The cursor is the old owner's server time: the new account's pull starts over.
        await store.putMeta(kSyncCursorMetaKey, '');
      case JpOwnerChoice.keepLocal:
        // A pick cut short after these steps repeats only the owner write ([_applied]). A
        // run cut short inside them repeats them: an empty record then writes no export.
        if (!_applied) {
          final log = await store.exportLog();
          if (studyLogHoldsRecord(log)) await _keep(owner, log, store);
          await _empty(store);
          _applied = true;
        }
      case JpOwnerChoice.startFresh:
        if (!_applied) {
          await _empty(store);
          _applied = true;
        }
    }
    await store.putMeta(kSyncOwnerMetaKey, id);
    return true;
  }

  /// Keeps [log] on the phone as [owner]'s record. An earlier kept record for [owner] is never
  /// replaced: [log] joins it, each event once (operator ruling a, Checkpoint 2026-11-21).
  Future<void> _keep(String owner, StudyLog log, JpStore store) async {
    final key = kKeptRecordMetaPrefix + owner;
    final earlier = await store.meta(key);
    final merged = earlier == null || earlier.isEmpty
        ? log
        : mergeStudyLogs(decodeStudyExport(earlier), log);
    await store.putMeta(
        key,
        encodeStudyExport(merged,
            exportedAt: (_clock ?? DateTime.now)().toUtc()));
  }

  /// Empties the phone's working record through the store's import: the log, the side
  /// events and the derived states go, and the sync cursor with them. The day plans go too
  /// (operator ruling b, Checkpoint 2026-11-21), so the new account receives no old plan. The
  /// replay flag is cleared, so the next sync pulls the whole record and replays only what it
  /// pulls. The switch time is kept ([kSyncSwitchedAtMetaKey]), so the backfill ignores the
  /// studied toggles this device makes from then on. The first pull is marked pending
  /// ([kSyncFirstPullPendingMetaKey]), so the backfill
  /// (`backfillStudied`, studied.dart) waits until the new account's record has landed. The
  /// studied flag is cleared after that mark: the import drops the old record's studied
  /// events, and a new record from an older build (seeds, no studied event) needs the
  /// backfill on a later launch. The mark comes before the clear because the backfill runs
  /// outside the host's step queue: a reader that sees the cleared flag must also see the
  /// pending mark, or it stamps the flag on the emptied record. Today's habit, habit asked and
  /// tip seen flags go too (operator ruling 2026-12-25), so the new account is asked the habit
  /// once and sees the tip once, as after the web's wipe. The device id and the migration flags
  /// stay.
  Future<void> _empty(JpStore store) async {
    await store.importLog(const StudyLog(), await _loadLookup(), scheduler);
    await store.clearDays();
    for (final key in const [
      kStudyHabitMetaKey,
      kStudyHabitAskedMetaKey,
      kTreeTipSeenMetaKey,
    ]) {
      await store.removeMeta(key);
    }
    await store.putMeta(
        kSyncSwitchedAtMetaKey, store.clock().toUtc().toIso8601String());
    await store.putMeta(kSyncFirstPullPendingMetaKey, '1');
    await store.putMeta(kStudiedFlag, '');
    await store.putMeta(kSyncReplayPendingMetaKey, '0');
  }

  Future<void> _run(String id, JpStore store) async {
    if (await store.meta(kSyncOwnerMetaKey) != id) {
      await store.putMeta(kSyncOwnerMetaKey, id);
    }
    await JpSync(
      store: store,
      remote: _remoteFor(id),
      lookup: await _loadLookup(),
      scheduler: scheduler,
      deviceName: deviceName,
      clock: _clock,
    ).run();
  }

  /// Starts the live listeners for [id], unless the host has no [liveDebounce], [id] is no
  /// longer signed in, account delete forgot it, they already run, or a stop came first. The
  /// remote listener hears changes newer than the sync cursor, this device's pushes left out.
  /// A remote listener error is reported and stops both; the next resume starts them again.
  /// [gen] is the generation read when the start was queued, so a stop that runs before this
  /// step (a sign-out during the sign-in sync) cancels it. A store that will not open is not
  /// reported here: the sync step queued before this one already reported it.
  Future<void> _startLive(String id, int gen) async {
    final debounce = liveDebounce;
    if (debounce == null ||
        gen != _liveGen ||
        _uid != id ||
        _deleted == id ||
        _liveUid == id) {
      return;
    }
    final JpStore store;
    try {
      store = await _openStore();
    } catch (_) {
      return;
    }
    final kept = await store.meta(kSyncCursorMetaKey);
    final device = await store.deviceId();
    if (gen != _liveGen || _uid != id || _liveUid != null) return;
    final cursor =
        kept == null || kept.isEmpty ? null : DateTime.parse(kept).toUtc();
    _liveUid = id;
    _remoteSub = _remoteFor(id)
        .changes(after: cursor, ignoreDevice: device)
        .listen((_) => _kick(id, gen, debounce),
            onError: (Object e, StackTrace s) {
      onError(e, s);
      if (gen == _liveGen) _stopLive();
    });
    _localSub = store.localWrites.listen((_) => _kick(id, gen, debounce));
  }

  /// A change: the wait starts over, and its end queues one sync for [id], the resume's sync.
  void _kick(String id, int gen, Duration debounce) {
    if (gen != _liveGen) return;
    _liveTimer?.cancel();
    _liveTimer = Timer(debounce, () {
      _liveTimer = null;
      if (gen != _liveGen || _uid != id) return;
      _step(() => _sync(id, ask: false));
    });
  }

  /// Stops the live listeners and any wait, at once: a cancelled subscription delivers nothing
  /// more, and a start or a wait begun before the stop does nothing after it. The caller's
  /// wipe is a later step, so it always runs after the stop.
  void _stopLive() {
    _liveGen++;
    _liveUid = null;
    _liveTimer?.cancel();
    _liveTimer = null;
    unawaited(_remoteSub?.cancel());
    unawaited(_localSub?.cancel());
    _remoteSub = null;
    _localSub = null;
  }

  /// The web wipe: the store's own wipe, then the browser's `jp.` keys. A store with no wipe
  /// throws, so the caller stops in place of reporting a wipe that never ran.
  Future<void> _wipe(JpStore store) async {
    if (store is! JpStoreMemory) {
      throw StateError('jp web wipe: store has no wipe');
    }
    await store.wipe();
    await _clearPrefs();
  }
}
