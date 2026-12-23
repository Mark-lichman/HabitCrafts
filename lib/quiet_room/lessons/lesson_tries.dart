// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The decisions of a lesson session, kept out of the widget so a plain test reaches them
// (plan 2026-12-16-lessons-and-learning-tree, Task 8, D3, D7, D9, D17, PIN-3, PIN-7).
//
// * The template each try logs, so the fold reads the try's own format ([templateOf]).
// * The source of an answer: a first run logs `Source.lesson`, a repeat `Source.lessonRepeat`
//   ([lessonSourceOf]). The fold credits the first and ignores the second (attempt.dart).
// * The order the screen shows choices and tiles in. It is fixed per try, so the same try
//   always reads the same way, and it never touches the fold.
// * Whether an answer is right ([isRightAnswer]) and the text of the right answer.
// * The gain line of the answer sheet ([LessonGain]): what the answer moved, read off the fold
//   (`countedProgressOf`, item_detail_widget.dart), or why it moved nothing.
// * The role label each voice carries (D17).
// * The example line a voice says ([voiceLineOf]), so a try on the learner's own sheet plays
//   its cached role voice (role_audio.dart, plan 2026-12-16-sheet-upload-and-extraction,
//   Task 6, D6).
//
// A say try is self-graded: the learner says the line aloud, reveals it, and taps Got it or
// Missed it, as the existing word cards do. The reveal is the design of a self-graded card, so
// it is not help. This plan scores no speech in a lesson, so Got it logs `Grade.self`, as the
// say card does, and earns no Say tick.

import '../../components/pages/quiet_room_mastery/attempt.dart';
import '../../components/pages/quiet_room_mastery/mastery_rule.dart'
    show AnswerProgress;
import 'lesson_model.dart';

/// The template an answer to [t] logs, or null for a try with no answer. Its format is the
/// try's own format, so the fold credits the format the try asked.
String? templateOf(LessonTry t) {
  final format = t.format;
  if (format == null) return null;
  return switch (format) {
    AttemptFormat.pick => t.kind == TryKind.pickCell
        ? AttemptTemplate.cell.name
        : AttemptTemplate.choose.name,
    AttemptFormat.hear => AttemptTemplate.hear.name,
    // The scored say card, never the Say-it track (`say`), which counts for nothing.
    AttemptFormat.say => AttemptTemplate.sayCard.name,
    AttemptFormat.write => t.kind == TryKind.buildTiles
        ? AttemptTemplate.typed.name
        : AttemptTemplate.fill.name,
  };
}

/// Whether the learner grades [t] themselves: a say try, which this plan does not score.
bool isSelfGraded(LessonTry t) => t.format == AttemptFormat.say;

/// Whether [t] asks the learner to produce the answer: build, fill or say.
bool isProduction(LessonTry t) =>
    t.format == AttemptFormat.write || t.format == AttemptFormat.say;

/// The source a lesson answer logs: [Source.lessonRepeat] in a repeat, else [Source.lesson].
Source lessonSourceOf({required bool repeat}) =>
    repeat ? Source.lessonRepeat : Source.lesson;

/// Whether [t] is answered by picking one of its choices.
bool isChoiceTry(LessonTry t) => t.answerable && t.choices.isNotEmpty;

/// A small hash of [text] that is the same on every run and every platform.
int _stableHash(String text) {
  var h = 17;
  for (final c in text.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

/// The order the screen shows [t]'s choices in, as indices into `t.choices`. The builder
/// lists the right answer first, so the screen turns the list by a step fixed per try.
List<int> choiceOrder(LessonTry t) {
  final n = t.choices.length;
  if (n == 0) return const [];
  final step = _stableHash(t.key) % n;
  return [for (var i = 0; i < n; i++) (i + step) % n];
}

/// The order the screen shows [t]'s tiles in, as indices into `t.tiles`. Fixed per try, and
/// never the sentence order when the sentence has two or more tiles.
List<int> tileOrder(LessonTry t) {
  final n = t.tiles.length;
  final order = [for (var i = 0; i < n; i++) i]..sort((a, b) {
      final byHash = _stableHash('${t.key}/$a/${t.tiles[a]}')
          .compareTo(_stableHash('${t.key}/$b/${t.tiles[b]}'));
      return byHash != 0 ? byHash : a.compareTo(b);
    });
  final inOrder = [for (var i = 0; i < n; i++) i];
  if (n >= 2 && _sameList(order, inOrder)) {
    return [...order.skip(1), order.first];
  }
  return order;
}

bool _sameList(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final RegExp _ignored = RegExp(r'[\s。、？！?!.,＿_]');

/// [text] with spaces, end marks and blanks dropped, so a typed answer compares by its
/// letters alone.
String _bare(String text) => text.replaceAll(_ignored, '');

/// Whether [given] answers [t]: the right answer or one the course accepts. A typed answer
/// compares without spaces and end marks. A pick compares the choice exactly.
bool isRightAnswer(LessonTry t, String given) {
  if (isChoiceTry(t)) return given == t.answer;
  final bare = _bare(given);
  if (bare.isEmpty) return false;
  return bare == _bare(t.answer) || t.accepted.any((a) => _bare(a) == bare);
}

/// The blank a fill-the-key prompt shows in place of the key (lesson_builder.dart).
const String kKeyBlank = '＿＿';

/// The right answer of [t] as the answer sheet shows it: the word with its meaning, the
/// sentence with its key filled in, or the built sentence.
String rightAnswerText(LessonTry t) => switch (t.kind) {
      TryKind.pickMeaning || TryKind.hearPick => '${t.prompt} · ${t.answer}',
      TryKind.rolePlay =>
        t.speaker == 'you' ? t.prompt : '${t.prompt} · ${t.answer}',
      TryKind.fillKey => t.prompt.contains(kKeyBlank)
          ? t.prompt.replaceFirst(kKeyBlank, t.answer)
          : t.answer,
      TryKind.sayIt => t.en.isEmpty ? t.answer : '${t.answer} · ${t.en}',
      // The kanji with its reading.
      TryKind.pickReading => '${t.prompt} · ${t.answer}',
      // The right sentence, with the page's reason when it gives one.
      TryKind.pickCorrection =>
        t.en.isEmpty ? t.answer : '${t.answer} · ${t.en}',
      TryKind.buildTiles ||
      TryKind.pickCell ||
      TryKind.newCard ||
      TryKind.ruleCard =>
        t.answer,
    };

/// The role label of a voice (D17): the speaker of a role-play line, else the narrator.
String roleLabel(String? speaker) => switch (speaker) {
      'staff' => 'Staff',
      'you' => 'You',
      _ => 'Narrator',
    };

/// The text a try's voice says: the line, word or sentence in Japanese.
String voiceTextOf(LessonTry t) => switch (t.kind) {
      TryKind.rolePlay => t.speaker == 'you' ? t.answer : t.prompt,
      // The hear try's prompt is the word in hiragana. A new card and a say try keep it as
      // the answer.
      TryKind.hearPick || TryKind.pickMeaning => t.prompt,
      TryKind.newCard || TryKind.sayIt => t.answer,
      TryKind.buildTiles => t.answer,
      TryKind.fillKey => t.prompt.contains(kKeyBlank)
          ? t.prompt.replaceFirst(kKeyBlank, t.answer)
          : t.answer,
      // A reading or correction pick plays no voice: it would say the answer (D13).
      TryKind.pickCell ||
      TryKind.ruleCard ||
      TryKind.pickReading ||
      TryKind.pickCorrection =>
        '',
    };

/// One example line a lesson try voices, for its cached role voice (plan
/// 2026-12-16-sheet-upload-and-extraction, Task 6, D6): [text] is what the try says, [line]
/// the sentence as printed, whose key names the voice file, and [speaker] picks the role
/// voice.
class VoiceLine {
  const VoiceLine({required this.text, required this.line, this.speaker});

  final String text;
  final String line;
  final String? speaker;

  @override
  bool operator ==(Object other) =>
      other is VoiceLine &&
      other.text == text &&
      other.line == line &&
      other.speaker == speaker;

  @override
  int get hashCode => Object.hash(text, line, speaker);

  @override
  String toString() => 'VoiceLine($text, $line, $speaker)';
}

/// Whether [t] voices one of its sheet's example lines: a role-play line, a sentence built
/// from tiles, or a sentence with its key filled in. A word's voice is no example line.
bool voicesExampleLine(LessonTry t) => switch (t.kind) {
      TryKind.rolePlay || TryKind.buildTiles || TryKind.fillKey => true,
      _ => false,
    };

final RegExp _spaces = RegExp(r'\s+');

/// [text] as a voice file key reads it: as printed, braces dropped ([plainOf]), and every
/// space dropped. `voiceText` in firebase/sheet_functions/voices.js reads a line the same way.
String voiceKeyText(String text) => plainOf(text).replaceAll(_spaces, '');

/// The example line of [lesson] whose voice says [text], or null when no example try says
/// it, as for a word.
///
/// The role-play try of a line names its speaker and its printed sentence (`prompt`), which
/// keys the voice file: a `you` line says its kana. A fill-the-key or tiles try carries no
/// speaker, and voices.js renders a speaker's line in the speaker's voice only. So such a
/// try takes the speaker of the role-play try of the same item with the same printed
/// sentence, and is a narrator line when the item has none.
VoiceLine? voiceLineOf(Lesson lesson, String text) {
  if (text.isEmpty) return null;
  for (final t in lesson.tries) {
    if (!voicesExampleLine(t) || voiceTextOf(t) != text) continue;
    if (t.kind == TryKind.rolePlay) {
      return VoiceLine(text: text, line: t.prompt, speaker: t.speaker);
    }
    final printed = voiceKeyText(text);
    for (final r in lesson.tries) {
      if (r.kind != TryKind.rolePlay || r.itemId != t.itemId) continue;
      if (voiceKeyText(r.prompt) != printed) continue;
      return VoiceLine(text: text, line: r.prompt, speaker: r.speaker);
    }
    return VoiceLine(text: text, line: text);
  }
  return null;
}

/// The lines of the answer sheet when an answer moved nothing.
const String kRepeatGrowsNothing = 'A repeat grows nothing.';
const String kRuleCardNoTick =
    'You opened the rule card, so this try earns no tick.';
const String kMissComesBack = 'It comes back in the misses round.';
const String kMissNoTick = 'No tick this time.';
const String kNoNewTick = 'No new tick this time.';

/// What one lesson answer grew, for the answer sheet: the fold's step ([progress]), or the
/// line that says why nothing grew ([line]). Exactly one is set.
class LessonGain {
  const LessonGain.grew(AnswerProgress this.progress) : line = null;
  const LessonGain.none(String this.line) : progress = null;

  final AnswerProgress? progress;
  final String? line;

  bool get grew => progress != null;

  @override
  String toString() => grew ? 'LessonGain($progress)' : 'LessonGain("$line")';
}

/// The gain of one answer. [progress] is what the fold moved that counts (`countedProgressOf`
/// over the item's states before and after, so a credit in a format already full is null,
/// #486). [repeat] marks a repeat, [ruleOpened] a try whose rule
/// card was opened before the answer, and [round] the try's round. Pure.
LessonGain lessonGainOf({
  required AnswerProgress? progress,
  required bool right,
  required bool repeat,
  required bool ruleOpened,
  required TryRound round,
}) {
  if (repeat) return const LessonGain.none(kRepeatGrowsNothing);
  if (progress != null) return LessonGain.grew(progress);
  if (ruleOpened) return const LessonGain.none(kRuleCardNoTick);
  if (!right) {
    return LessonGain.none(
        round == TryRound.first ? kMissComesBack : kMissNoTick);
  }
  return const LessonGain.none(kNoNewTick);
}

/// The tick an answer earned for an item the catalog does not know, from the item's credits
/// in [format] before and after the answer (`formatCredits`): the fold leaves such an item's
/// state alone, so its credits are read off the log by the same rule. Null when nothing grew.
AnswerProgress? creditProgress(AttemptFormat format, int before, int after) {
  final need = kFormatCreditsNeeded[format]!;
  if (after <= before || before >= need) return null;
  return AnswerProgress.tick(format, after < need ? after : need);
}

/// The picture files a lesson's words show, mapped to the word: the word large and its
/// meaning label a picture after an answer (D9). [items] are the lesson's items and, when the
/// caller has it, the rest of its sheet's.
Map<String, LessonItem> picturesOf(Iterable<LessonItem> items) => {
      for (final i in items)
        if (i.picture != null) i.picture!: i,
    };

/// The rule cards of [lesson]: its tries of kind [TryKind.ruleCard], in lesson order.
///
/// A pattern split across lessons keeps its rule card in the lesson that starts it
/// (`lesson_builder.dart`, #568). So with [sheet], the rule cards that the sheet's other
/// lessons hold for an item of [lesson] follow, in sheet order. A card is listed once, by
/// its try key. A card of an item that [lesson] does not hold is left out.
List<LessonTry> ruleCardsOf(Lesson lesson, {LessonSheet? sheet}) {
  final own = {for (final i in lesson.items) i.id};
  final seen = <String>{};
  return [
    for (final t in lesson.tries)
      if (t.kind == TryKind.ruleCard && seen.add(t.key)) t,
    for (final l in sheet?.lessons ?? const <Lesson>[])
      for (final t in l.tries)
        if (t.kind == TryKind.ruleCard &&
            own.contains(t.itemId) &&
            seen.add(t.key))
          t,
  ];
}

/// The rule cards of [lesson] ([ruleCardsOf], with [sheet]) with [itemId]'s own first, so
/// the card a try needs is on top.
List<LessonTry> ruleCardsFor(Lesson lesson, String itemId,
    {LessonSheet? sheet}) {
  final all = ruleCardsOf(lesson, sheet: sheet);
  return [
    ...all.where((t) => t.itemId == itemId),
    ...all.where((t) => t.itemId != itemId),
  ];
}
