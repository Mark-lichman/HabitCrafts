// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The study habit, asked once on Today (plan 2026-12-19-navigation-and-journeys, Task 14,
// from the prototype's "When will you study?" card, study-commit.js). The one-screen start
// asks no habit (Task 13, D9), so Today asks it: when (a cue), around (a time) and where (a
// place), shown back as one sentence ([StudyHabit.sentence]) before it saves.
//
// [StudyHabitCard] draws the ask. That is my study time saves the habit, and Skip saves
// none. Either one marks the habit asked ([kStudyHabitAskedMetaKey]), so Today never asks
// again. [TonightPanel] (tonight_card.dart) reads and writes both flags in the study store's
// meta, and the practice card shows a saved habit as its time line ([StudyHabit.timeLine]).

import 'dart:convert';

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrCard, qrText;
import '/components/pages/quiet_room_mastery/jp_store.dart' show JpStore;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_controls.dart';

/// The study store flag set once Today asked the habit: saved or skipped.
const String kStudyHabitAskedMetaKey = 'today.habitAsked';

/// The study store flag that holds the saved habit as JSON ([StudyHabit.encode]).
const String kStudyHabitMetaKey = 'today.habit';

/// The cues the ask offers, from the prototype.
const List<String> kStudyCues = [
  'After dinner',
  'After my last class',
  'On the bus home',
  'When I pick up my phone to scroll',
];

/// The times the ask offers.
const List<String> kStudyTimes = ['17:30', '19:30', '21:00'];

/// The places the ask offers. The last one names no place in the sentence.
const List<String> kStudyPlaces = [
  'At my desk',
  'In bed',
  'At the library',
  'Wherever I am',
];

const String kStudyHabitQuestion = 'When will you study?';
const String kStudyHabitLead =
    'Pick when and where. Your practice is short enough to fit.';
const String kStudyHabitWhen = 'When';
const String kStudyHabitAround = 'Around';
const String kStudyHabitWhere = 'Where';
const String kStudyHabitSave = 'That is my study time';
const String kStudyHabitSkip = 'Skip';

/// The key of the habit ask.
const ValueKey<String> kStudyHabitCardKey = ValueKey('today-habit-ask');

/// The key of the practice card's habit line.
const ValueKey<String> kStudyHabitLineKey = ValueKey('today-habit-line');

/// A study habit: a cue, a time and a place.
@immutable
class StudyHabit {
  const StudyHabit(
      {required this.cue, required this.time, required this.place});

  final String cue;
  final String time;
  final String place;

  /// The place as the sentence reads it: none for "Wherever I am".
  String get _placePart =>
      place == kStudyPlaces.last ? '' : ', ${place.toLowerCase()}';

  /// "After dinner, at my desk, around 19:30, I will do one short practice."
  String get sentence =>
      '$cue$_placePart, around $time, I will do one short practice.';

  /// The practice card's line: "After dinner, at my desk, around 19:30".
  String get timeLine => '$cue$_placePart, around $time';

  String encode() => jsonEncode({'cue': cue, 'time': time, 'place': place});

  /// The habit [raw] holds, or null when it is absent or unreadable.
  static StudyHabit? decode(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final cue = m['cue'], time = m['time'], place = m['place'];
      if (cue is! String || time is! String || place is! String) return null;
      return StudyHabit(cue: cue, time: time, place: place);
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is StudyHabit &&
      other.cue == cue &&
      other.time == time &&
      other.place == place;

  @override
  int get hashCode => Object.hash(cue, time, place);
}

/// Saves [habit] to [store], or none when null, and marks the habit asked.
Future<void> saveStudyHabit(JpStore store, StudyHabit? habit) async {
  if (habit != null) await store.putMeta(kStudyHabitMetaKey, habit.encode());
  await store.putMeta(kStudyHabitAskedMetaKey, '1');
}

/// The habit ask on Today: When, Around and Where, the sentence, then That is my study time,
/// which calls [onSave] with the habit, and Skip, which calls it with null.
class StudyHabitCard extends StatefulWidget {
  const StudyHabitCard({super.key = kStudyHabitCardKey, required this.onSave});

  final ValueChanged<StudyHabit?> onSave;

  @override
  State<StudyHabitCard> createState() => _StudyHabitCardState();
}

class _StudyHabitCardState extends State<StudyHabitCard> {
  String _cue = kStudyCues.first;
  String _time = kStudyTimes[1];
  String _place = kStudyPlaces.first;

  StudyHabit get _habit => StudyHabit(cue: _cue, time: _time, place: _place);

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final label = qrText(t, size: 11, weight: FontWeight.w600, color: t.sage700)
        .copyWith(letterSpacing: 11 * 0.08);
    Widget chips(String name, List<String> values, String current,
            ValueChanged<String> pick) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: QuietRoomMetrics.space12),
          Text(name.toUpperCase(), style: label),
          const SizedBox(height: QuietRoomMetrics.space4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final v in values)
              ChoiceChip(
                key: ValueKey('habit-$name $v'),
                label: Text(v, style: qrText(t, size: 13)),
                selected: v == current,
                onSelected: (_) => setState(() => pick(v)),
              ),
          ]),
        ]);
    return QrCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(kStudyHabitQuestion,
            style: qrText(t,
                size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
        const SizedBox(height: 2),
        Text(kStudyHabitLead, style: qrText(t, size: 13, color: t.inkMuted)),
        chips(kStudyHabitWhen, kStudyCues, _cue, (v) => _cue = v),
        chips(kStudyHabitAround, kStudyTimes, _time, (v) => _time = v),
        chips(kStudyHabitWhere, kStudyPlaces, _place, (v) => _place = v),
        const SizedBox(height: QuietRoomMetrics.space12),
        Text(_habit.sentence,
            key: const ValueKey('habit-sentence'),
            style: qrText(t, size: 14, weight: FontWeight.w600)),
        const SizedBox(height: QuietRoomMetrics.space12),
        Wrap(spacing: 8, runSpacing: 4, children: [
          QrSecondaryButton(
            key: const ValueKey('habit-save'),
            label: kStudyHabitSave,
            onPressed: () => widget.onSave(_habit),
          ),
          QrQuietLink(
            key: const ValueKey('habit-skip'),
            label: kStudyHabitSkip,
            onPressed: () => widget.onSave(null),
          ),
        ]),
      ]),
    );
  }
}
