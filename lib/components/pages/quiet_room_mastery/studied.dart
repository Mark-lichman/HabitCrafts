// Studied lessons as a stored fact (plan 2026-11-30, Task 5, D10).
//
// Which lessons the learner has studied is a `studied` event per change (jp_event.dart): the
// lesson kind (`words` or `grammar`), the lesson number and on or off. A word lesson and a
// grammar lesson with the same number are separate facts. The events are side events: every
// store keeps them, sync and export write them back, and they never reach the replay of
// answers. The studied set ([resolveStudied]) is the latest event per lesson by
// [compareEvents], so every device lands on the same set whatever order the events arrived in
// (last write wins). An event whose body names no lesson kind this build knows is kept and moves
// nothing.
//
// Where the events come from:
//   * the first launch: `seedFromLessons` (seed.dart) records the lessons ticked at the seed
//     confirmation, the default set unless the learner changed it ([recordStudiedSet]);
//   * a store seeded by a build before this one, which kept no such fact: its first launch on
//     this build records the lessons its seeded items and its items with an SRS state belong
//     to ([backfillStudied]), and, after an account switch empties the record, the first
//     launch after the new account's first pull (kSyncFirstPullPendingMetaKey);
//   * a change on the sheets ([setStudied]).
//
// "Met" ([metItems]): an item on a studied lesson. A word is also met when a word on a studied
// word lesson has the same hiragana and the same meaning, so a word taught again in a later
// lesson is met, but a homograph (は "tooth" and は "leaf") is not. A grammar point and a
// particle follow their grammar lesson. A foundation item (no lesson) is met once any lesson is
// studied, as the seed covers it (`SeedLessons.covers`).

import 'attempt.dart' show ItemKind;
import 'item_catalog.dart';
import 'jp_event.dart';
import 'jp_store.dart';
import 'seed.dart' show SeedLessons, kSeedFlag;

/// The store flag set once the studied lessons are recorded on this store: by the first-launch
/// seed or by [backfillStudied]. An account switch clears it to an empty value
/// (jp_sync_host_service.dart), and an empty value reads as not set.
const String kStudiedFlag = 'studied.v1';

/// The two kinds of lesson a `studied` event names.
enum StudiedKind {
  words(kStudiedWords),
  grammar(kStudiedGrammar);

  const StudiedKind(this.wire);

  /// The `lessonKind` written in the event body.
  final String wire;
}

/// The body of a `studied` event: [lesson] of [kind] marked [on] or off.
Map<String, dynamic> studiedBody(StudiedKind kind, int lesson, bool on) =>
    {'lessonKind': kind.wire, 'lesson': lesson, 'on': on};

/// The studied set among [events]: per lesson, the latest `studied` event by [compareEvents].
/// An event with no readable lesson ([studiedSubjectOf]) or an `on` that is not a bool is left
/// out. Other kinds are ignored. Pure.
SeedLessons resolveStudied(Iterable<JpEvent> events) {
  final latest = latestBySubject([
    for (final e in events)
      if (e.kind == JpEventKind.studied && e.body['on'] is bool) e
  ], JpEventKind.studied);
  final words = <int>{};
  final grammar = <int>{};
  for (final e in latest.values) {
    if (e.body['on'] != true) continue;
    final lesson = e.body['lesson'] as int;
    (e.body['lessonKind'] == kStudiedWords ? words : grammar).add(lesson);
  }
  return SeedLessons(wordLessons: words, grammarLessons: grammar);
}

/// The studied set [store] holds.
Future<SeedLessons> studiedLessons(JpStore store) async =>
    resolveStudied(await store.eventsOfKind(JpEventKind.studied));

/// Marks [lesson] of [kind] studied ([on]) or not, at [atUtc] or the store clock's time.
Future<JpEvent> setStudied(JpStore store, StudiedKind kind, int lesson, bool on,
        {DateTime? atUtc}) =>
    store.appendLocalEvent(JpEventKind.studied, studiedBody(kind, lesson, on),
        atUtc: atUtc);

/// Moves [store]'s studied set to [lessons]: an `on` event for each lesson [lessons] holds and
/// the store does not, an `off` event for each lesson the store holds and [lessons] does not.
/// A lesson already right gets no event. Returns the events written.
Future<List<JpEvent>> recordStudiedSet(JpStore store, SeedLessons lessons,
    {required DateTime atUtc}) async {
  final held = await studiedLessons(store);
  final written = <JpEvent>[];
  Future<void> move(StudiedKind kind, Set<int> from, Set<int> to) async {
    final lessons = {...from, ...to}.toList()..sort();
    for (final l in lessons) {
      final on = to.contains(l);
      if (on == from.contains(l)) continue;
      written.add(await setStudied(store, kind, l, on, atUtc: atUtc));
    }
  }

  await move(StudiedKind.words, held.wordLessons, lessons.wordLessons);
  await move(StudiedKind.grammar, held.grammarLessons, lessons.grammarLessons);
  return written;
}

/// The lessons [itemIds] belong to in [catalog]: a word's word lesson, a grammar
/// point's or a particle's grammar lesson. A foundation item and an id the catalog does not
/// hold name no lesson. Pure.
SeedLessons lessonsOfItems(ItemCatalog catalog, Iterable<String> itemIds) {
  final words = <int>{};
  final grammar = <int>{};
  for (final id in itemIds) {
    final item = catalog.byId(id);
    final lesson = item?.lesson;
    if (item == null || lesson == null || item.isFoundation) continue;
    switch (item.kind) {
      case ItemKind.word:
        words.add(lesson);
      case ItemKind.grammar || ItemKind.particle:
        grammar.add(lesson);
      default:
        break;
    }
  }
  return SeedLessons(wordLessons: words, grammarLessons: grammar);
}

/// Records the studied lessons of a store a build before this one seeded (see the file
/// comment), once: when the seed has run and [kStudiedFlag] is not set (or empty: an account
/// switch clears it, jp_sync_host_service.dart). A store that already holds a `studied` event
/// (one synced from another device) takes no backfill. Returns whether it wrote any event.
///
/// After an account switch, the `studied` events this device wrote at or after the switch time
/// ([kSyncSwitchedAtMetaKey]) do not count as held: a Sheets toggle made while the first pull
/// was pending must not block the rebuild (operator ruling, 2026-12-04). The rebuild then
/// writes no event for a lesson such a toggle names, so the later toggle still wins. With no
/// switch time kept, every held `studied` event counts.
///
/// The events carry the old seed's time, not [nowUtc]: the time in the [kSeedFlag] value, else
/// the earliest seed event's, else [nowUtc]. The backfill only rebuilds the seed's choice, so a
/// real studied change made since, on any device, stays newer and wins (last write wins).
/// [kStudiedFlag] still records [nowUtc].
///
/// After an account switch ([kStudiedFlag] is empty), the order of the two sources turns: the
/// earliest seed event's time, else the time in the [kSeedFlag] value, else [nowUtc]. The
/// switch keeps [kSeedFlag], which holds the previous account's seed time on this device, and
/// the seed events are the new account's own.
///
/// After an account switch, the backfill waits until the new account's first pull completes
/// ([kSyncFirstPullPendingMetaKey] is `1` until then): it writes nothing and leaves
/// [kStudiedFlag] empty, so each launch retries (operator ruling, 2026-12-02). The first launch
/// after that pull writes [kStudiedFlag], even with nothing to rebuild, so SRS states from
/// later learning never trigger the backfill.
///
/// The lessons come from the seeded item ids and the item ids that hold an SRS state. The seed
/// writes no seed row for an item that already holds a state, so the seed rows alone miss a
/// lesson whose items were all known at seed time. The trade-off: a lesson the learner skipped
/// at the seed but with some items already known is marked studied too (operator ruling,
/// Phase 1 Checkpoint, 2026-12-01). The learner can untick it on the sheets.
Future<bool> backfillStudied(JpStore store, ItemCatalog catalog,
    {required DateTime nowUtc}) async {
  final seedFlag = await store.meta(kSeedFlag);
  if (seedFlag == null) return false;
  final studiedFlag = await store.meta(kStudiedFlag);
  if ((studiedFlag ?? '').isNotEmpty) return false;
  // Never set (null) is a store an older build seeded. Empty is an account switch.
  final switched = studiedFlag != null;
  // An account switch waits for the new account's first pull: leave the flag empty, so each
  // launch retries until the pull lands (operator ruling, 2026-12-02).
  if (await store.meta(kSyncFirstPullPendingMetaKey) == '1') return false;
  final at = nowUtc.toUtc();
  var wrote = false;
  // After a switch, this device's own studied events since the switch are Sheets toggles
  // made while the first pull was pending: they are not the new account's record, so they
  // do not block the rebuild (operator ruling, 2026-12-04).
  final switchedAt = switched
      ? DateTime.tryParse(await store.meta(kSyncSwitchedAtMetaKey) ?? '')
      : null;
  final device = switchedAt == null ? null : await store.deviceId();
  final ownSinceSwitch = <JpEvent>[];
  final accountEvents = <JpEvent>[];
  for (final e in await store.eventsOfKind(JpEventKind.studied)) {
    final own = device != null &&
        e.deviceId == device &&
        !e.atUtc.isBefore(switchedAt!);
    (own ? ownSinceSwitch : accountEvents).add(e);
  }
  if (accountEvents.isEmpty) {
    final seeds = await store.seeds();
    final srsIds = (await store.allSrs()).keys;
    final lessons = lessonsOfItems(catalog, {
      for (final s in seeds) s.itemId,
      ...srsIds,
    });
    DateTime? earliestSeed;
    for (final s in seeds) {
      if (earliestSeed == null || s.atUtc.isBefore(earliestSeed)) {
        earliestSeed = s.atUtc;
      }
    }
    // A cleared (empty) studied flag marks an account switch: the seed flag still holds the
    // previous account's seed time, so the new account's own seed rows come before it.
    final flagTime = DateTime.tryParse(seedFlag);
    final seededAt = (switched
            ? earliestSeed ?? flagTime ?? at
            : flagTime ?? earliestSeed ?? at)
        .toUtc();
    // The account holds no studied event, so the rebuild writes an `on` event per lesson. A
    // lesson this device toggled since the switch gets none: the toggle is later than the old
    // seed time and would win by event time anyway, and leaving it out keeps it winning when
    // the stamp falls back to [nowUtc].
    final toggled = {
      for (final e in ownSinceSwitch) studiedSubjectOf(e.body),
    };
    for (final (kind, held) in [
      (StudiedKind.words, lessons.wordLessons),
      (StudiedKind.grammar, lessons.grammarLessons),
    ]) {
      for (final l in held.toList()..sort()) {
        if (toggled.contains(studiedSubjectOf(studiedBody(kind, l, true)))) {
          continue;
        }
        await setStudied(store, kind, l, true, atUtc: seededAt);
        wrote = true;
      }
    }
  }
  await store.putMeta(kStudiedFlag, at.toIso8601String());
  return wrote;
}

/// The hiragana and meaning a word is matched by: its title and its card's meaning (the
/// first probe's text when it has no card), each trimmed, the meaning in lower case.
({String hiragana, String meaning}) _wordKey(ItemDef item) {
  final card = item.probes.where((p) => p.id == 'card').firstOrNull ??
      item.probes.firstOrNull;
  return (
    hiragana: item.title.trim(),
    meaning: (card?.text ?? '').trim().toLowerCase(),
  );
}

/// The ids of the [items] met under [studied] (see the file comment). Pure.
Set<String> metItems(Iterable<ItemDef> items, SeedLessons studied) {
  final all = items.toList();
  final studiedWords = {
    for (final i in all)
      if (i.kind == ItemKind.word &&
          i.lesson != null &&
          studied.wordLessons.contains(i.lesson))
        _wordKey(i)
  };
  return {
    for (final i in all)
      if (studied.covers(i) ||
          (i.kind == ItemKind.word && studiedWords.contains(_wordKey(i))))
        i.id
  };
}
