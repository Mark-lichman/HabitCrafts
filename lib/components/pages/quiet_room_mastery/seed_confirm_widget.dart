// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The seed confirmation (plan 2026-11-02, Task 20, D7, D21, PIN-7, PIN-12). On a first launch
// the app asks which lessons Mark has already studied before it seeds them: one tick per
// lesson, word lessons and grammar lessons apart, and one Confirm.
//
// The default ticks (`defaultSeedLessons`): word lessons 2 to 30 and grammar lessons 26 to 31
// (seed.dart's constants). The grammar lesson last opened (the store's latest `last_lesson`
// event, speak_lesson_events.dart), extends
// the grammar ticks to it when it is past 31, so lessons studied beyond the plan's range come
// in too. It never unticks one: a lesson reopened for review is no sign the later ones were
// not studied. When the store already holds a studied set (`studied` events synced from another
// device, plan 2026-11-30 Task 5, D10), the ticks start from that set instead, and Confirm
// writes only the lessons Mark changed (`recordStudiedSet`, studied.dart). A synced lesson
// this catalog lacks is not shown, and Confirm keeps it as it stands (`withHeldOutsideCatalog`,
// seed.dart).
//
// Any lesson can be unticked: its items stay New and out of the daily practice, and arrive only
// through a goal that uses them or once the lesson is ticked on the sheets (seed.dart). Beside
// each section heading a toggle reads Select all, or Clear all once every lesson of that
// section is ticked; the ticked count and Confirm follow it. Confirm with no lesson ticked is
// allowed: it seeds nothing, not even the foundation items. Confirm calls `seedFromLessons`
// with the ticked set, the device's
// `SharedPreferences` and the decoded `jp_grammar.json`, passed together so the v2 keys import
// through the store's migration. The seed writes no attempt and no clear (PIN-7).
//
// An account whose only material is its own sheets has no course grammar
// (`JpGrammarData.loadOrNoCourse` gives null). Its Confirm seeds the ticked lessons and the
// studied set as above, but passes no prefs and no grammar, so the v2 import does not run:
// the v2 keys name course grammar points, which this account has none of. The import's flag
// stays unset. Any other grammar load failure fails the Confirm as before.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/report_caught.dart';
import '../quiet_room_grammar/jp_study_kit.dart';
import 'attempt.dart' show ItemKind;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'local_day.dart';
import 'review_page.dart' show QrLoudButton, qrLoadingOr;
import 'seed.dart';
import 'speak_lesson_events.dart' show readLastGrammarLesson;
import 'studied.dart' show studiedLessons;

export 'seed.dart' show catalogLessons;

/// The `SharedPreferences` key an older build kept the grammar lesson last opened under. The
/// lesson now lives in the study store as `last_lesson` events, which the grammar screen and
/// the lesson path write (ASK-11, plan 2026-11-19, Task 13). The store's one-time import
/// (`importSpeakAndLessonPrefs`) reads this key; nothing writes it any more.
const String kLastGrammarLessonKey = 'jp.grammar.lastLesson';

/// The toggle beside each section heading: Select all, or Clear all when every lesson of the
/// section is ticked.
const String kSeedSelectAll = 'Select all';
const String kSeedClearAll = 'Clear all';

/// The lessons ticked before Mark changes anything (see the file comment). A non-empty
/// [studied] set (studied lessons synced from another device) is ticked as it stands, cut to
/// the catalog's lessons. Pure.
SeedLessons defaultSeedLessons(ItemCatalog catalog,
    {int? lastGrammarLesson, SeedLessons? studied}) {
  if (studied != null && !studied.isEmpty) {
    return SeedLessons(
      wordLessons: {
        for (final l in catalogLessons(catalog, ItemKind.word))
          if (studied.wordLessons.contains(l)) l
      },
      grammarLessons: {
        for (final l in catalogLessons(catalog, ItemKind.grammar))
          if (studied.grammarLessons.contains(l)) l
      },
    );
  }
  final standard = SeedLessons.standard();
  final lastGrammar =
      lastGrammarLesson != null && lastGrammarLesson > kSeedLastGrammarLesson
          ? lastGrammarLesson
          : kSeedLastGrammarLesson;
  return SeedLessons(
    wordLessons: {
      for (final l in catalogLessons(catalog, ItemKind.word))
        if (standard.wordLessons.contains(l)) l
    },
    grammarLessons: {
      for (final l in catalogLessons(catalog, ItemKind.grammar))
        if (l >= kSeedFirstGrammarLesson && l <= lastGrammar) l
    },
  );
}

class SeedConfirmWidget extends StatefulWidget {
  const SeedConfirmWidget({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.onSeeded,
  });

  static String routeName = 'quietRoomSeedConfirm';
  static String routePath = '/quietRoomSeedConfirm';

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;
  final Clock clock;

  /// Called once the seed is written. Null goes to the home (`/`), or pops where no router is.
  final VoidCallback? onSeeded;

  @override
  State<SeedConfirmWidget> createState() => _SeedConfirmWidgetState();
}

class _SeedConfirmWidgetState extends State<SeedConfirmWidget> {
  JpStore? _store;
  ItemCatalog? _catalog;
  List<int> _wordLessons = const [];
  List<int> _grammarLessons = const [];
  Set<int> _words = {};
  Set<int> _grammar = {};
  Object? _loadError;
  String? _seedError;
  bool _busy = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final catalog = _catalog ??= widget.catalog ?? await ItemCatalog.load();
      final ticks = defaultSeedLessons(catalog,
          lastGrammarLesson: await readLastGrammarLesson(store),
          studied: await studiedLessons(store));
      if (!mounted) return;
      setState(() {
        _store = store;
        _wordLessons = catalogLessons(catalog, ItemKind.word);
        _grammarLessons = catalogLessons(catalog, ItemKind.grammar);
        _words = {...ticks.wordLessons};
        _grammar = {...ticks.grammarLessons};
        _loaded = true;
      });
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the seed lessons');
      if (mounted) setState(() => _loadError = e);
    }
  }

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _seedError = null;
    });
    try {
      final now = widget.clock.now();
      final grammar = await JpGrammarData.loadOrNoCourse();
      await seedFromLessons(
        localDay(now),
        _store!,
        _catalog!,
        lessons: SeedLessons(wordLessons: _words, grammarLessons: _grammar),
        prefs: grammar == null ? null : await SharedPreferences.getInstance(),
        grammar: grammar,
        nowUtc: now.toUtc(),
      );
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving the seed lessons');
      if (mounted) {
        setState(() {
          _busy = false;
          _seedError = 'Could not save the lessons: $e';
        });
      }
      return;
    }
    if (!mounted) return;
    final onSeeded = widget.onSeeded;
    if (onSeeded != null) {
      onSeeded();
    } else if (GoRouter.maybeOf(context) != null) {
      context.go('/');
    } else {
      await Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    if (!_loaded) {
      return QrStudyScaffold(
          showBack: false,
          child:
              qrLoadingOr(context, _loadError, 'Could not load the lessons:'));
    }
    final ticked = _words.length + _grammar.length;
    return QrStudyScaffold(
      showBack: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        children: [
          Text('Which lessons have you studied?', style: qrTitle(t, size: 26)),
          const SizedBox(height: 8),
          Text(
              'The ticked lessons go into your review queue. Nothing counts as '
              'mastered until you answer it over time.',
              style: qrText(t, color: t.inkMuted)),
          const SizedBox(height: 6),
          Text(
              'Untick a lesson you have not studied. Its items stay out of your '
              'daily practice until you tick the lesson or a goal uses them. With no '
              'lesson ticked, new items start with the lesson card on home.',
              style: qrText(t, color: t.inkMuted)),
          const SizedBox(height: 20),
          _group(t, 'Vocabulary lessons', 'word', _wordLessons, _words),
          const SizedBox(height: 18),
          _group(t, 'Grammar lessons', 'grammar', _grammarLessons, _grammar),
          const SizedBox(height: 22),
          Text('$ticked lessons ticked',
              style: qrText(t, size: 12.5, color: t.inkMuted)),
          const SizedBox(height: 10),
          if (_seedError != null) ...[
            Text(_seedError!, style: qrText(t, color: t.clay600)),
            const SizedBox(height: 10),
          ],
          QrLoudButton(label: 'Confirm', onPressed: _busy ? null : _confirm),
        ],
      ),
    );
  }

  Widget _group(QuietRoomTokens t, String title, String key, List<int> lessons,
      Set<int> on) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: Text(title,
                style: qrText(t,
                    size: 13, weight: FontWeight.w600, color: t.sage700)),
          ),
          _allToggle(t, key, lessons, on),
        ]),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final l in lessons)
              QrPill(
                key: ValueKey('seed-$key-$l'),
                label: '$l',
                on: on.contains(l),
                onTap: _busy
                    ? () {}
                    : () => setState(
                        () => on.contains(l) ? on.remove(l) : on.add(l)),
              ),
          ],
        ),
      ],
    );
  }

  /// Select all, or Clear all once every lesson of the section is ticked. A section with no
  /// lessons reads Select all and ticks nothing.
  Widget _allToggle(
      QuietRoomTokens t, String key, List<int> lessons, Set<int> on) {
    final all = lessons.isNotEmpty && lessons.every(on.contains);
    return TextButton(
      key: ValueKey('seed-$key-all'),
      onPressed: _busy
          ? null
          : () => setState(() => all ? on.clear() : on.addAll(lessons)),
      child: Text(all ? kSeedClearAll : kSeedSelectAll,
          style:
              qrText(t, size: 13, weight: FontWeight.w600, color: t.brand600)),
    );
  }
}
