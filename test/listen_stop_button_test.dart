// The Stop button beside the listening bars (#423). In a noisy room the learner need not wait
// for the 20-second listen cap: Stop ends the listen at once and the check scores what was
// heard, through `PronunciationService.stopListening`.
//   * The session say cards (probe_widgets.dart): the word card's Say it and the sentence's
//     Say it each show Stop while the microphone is open, and a tap hands on a scored draft.
//   * The speak drill (quiet_room_speak_widget.dart): Stop scores the sentence. Cancel still
//     throws a false start away and scores nothing.
//
// Each test runs the real PronunciationService on a fake microphone and a fake clock, in a
// room whose steady noise sits above the old -40 dBFS speech level.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/pronunciation_service.dart';

import 'quiet_room_speak_test.dart'
    show FakeClock, FakeMic, Rig, buttonAction, fixture, pcm;

const _goodFixture =
    'firebase/speech_functions/fixtures/azure-reply-L26-1-mark.json';

const _loud = 8000; // about -12 dBFS
const _noise = 580; // about -35 dBFS: steady room noise

final _word = ItemDef(
  id: 'L30_02',
  kind: ItemKind.word,
  title: 'かばん',
  prereqLevel: 1,
  lesson: 30,
  probes: const [
    ProbeDef(
        id: 'spoken',
        template: 'spoken',
        text: 'bag',
        answer: 'かばん',
        production: true),
    ProbeDef(
        id: 'typed',
        template: 'typed',
        text: 'bag',
        answer: 'かばん',
        production: true),
  ],
);

final _grammar = ItemDef(
  id: 'mari.L26.1',
  kind: ItemKind.grammar,
  title: '〜んです',
  prereqLevel: 2,
  lesson: 26,
  probes: const [
    ProbeDef(
        id: 'ex0',
        template: kSayItTemplate,
        text: 'あたまが いたいんです。',
        answer: 'あたまが いたいんです。',
        production: true,
        selfGraded: true,
        scored: false),
  ],
);

const _state = MasteryState(itemId: 'x', status: MasteryStatus.learning);

/// A real service on a fake microphone and clock, scoring with the good fixture.
class _Card {
  final FakeMic mic = FakeMic();
  final FakeClock clock = FakeClock();
  final List<Map<String, Object?>> sent = [];
  final List<DrillAnswer> answers = [];
  late final PronunciationService service = PronunciationService(
    recorder: mic,
    clock: clock,
    signIn: () async {},
    score: (payload) async {
      sent.add(payload);
      return fixture(_goodFixture);
    },
  );

  Future<void> pump(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SingleChildScrollView(child: card))));
    await tester.pump();
  }

  /// Feeds [ms] of audio at [amp] in 100 ms chunks, advancing the clock with it.
  Future<void> feed(WidgetTester tester, int amp, int ms) async {
    for (var t = 0; t < ms; t += 100) {
      if (!mic.open) return;
      clock.advance(const Duration(milliseconds: 100));
      mic.ctl!.add(pcm(amp, 100));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
  }

  /// Taps Say it, says the answer over room noise, and keeps the noise going: the listen
  /// would run on to the cap, so only Stop ends it in time.
  Future<void> sayOverNoise(WidgetTester tester) async {
    await tester.tap(find.text('Say it'));
    await settle(tester);
    expect(mic.open, isTrue);
    await feed(tester, _noise, 500);
    await feed(tester, _loud, 800);
    await feed(tester, _noise, 500);
  }
}

void main() {
  group('the session say cards (probe_widgets.dart)', () {
    testWidgets('the word card: Stop ends the listen and the answer is scored',
        (tester) async {
      final c = _Card();
      await c.pump(
          tester,
          WordRecallProbe(
              item: _word,
              probe: _word.probes.first,
              state: _state,
              pronunciation: c.service,
              onAnswer: c.answers.add));
      expect(find.text('Stop'), findsNothing,
          reason: 'Stop shows only while the microphone is open');

      await c.sayOverNoise(tester);
      expect(find.text('Stop'), findsOneWidget);
      expect(c.answers, isEmpty, reason: 'room noise keeps the listen open');

      await tester.tap(find.text('Stop'));
      await c.settle(tester);
      expect(c.mic.open, isFalse);
      expect(c.sent, hasLength(1), reason: 'what was heard is scored');
      expect(c.answers, hasLength(1), reason: 'the check finished');
      expect(c.answers.single.grade, Grade.clear);
      expect(find.text('Stop'), findsNothing);
    });

    testWidgets(
        'the sentence card: Stop ends the listen and the answer is '
        'scored', (tester) async {
      final c = _Card();
      await c.pump(
          tester,
          SayItProbe(
              item: _grammar,
              probe: _grammar.probes.single,
              state: _state,
              pronunciation: c.service,
              onAnswer: c.answers.add));
      await c.sayOverNoise(tester);
      expect(c.answers, isEmpty);

      await tester.tap(find.text('Stop'));
      await c.settle(tester);
      expect(c.sent, hasLength(1));
      expect(c.answers, hasLength(1), reason: 'the check finished');
      expect(c.answers.single.grade, Grade.clear);
    });
  });

  group('the speak drill (quiet_room_speak_widget.dart)', () {
    testWidgets('Stop ends the listen and scores the sentence', (tester) async {
      final rig = Rig(reply: fixture(_goodFixture));
      await rig.open(tester);
      await rig.tapSpeak(tester);
      await rig.feed(tester, _noise, 500);
      await rig.feed(tester, _loud, 800);
      await rig.feed(tester, _noise, 500);
      expect(rig.mic.open, isTrue, reason: 'room noise keeps the listen open');
      expect(buttonAction(tester, 'Stop'), isNotNull);

      await tester.tap(find.text('Stop'));
      await rig.settle(tester);
      expect(rig.mic.open, isFalse);
      expect(rig.sent, hasLength(1), reason: 'what was heard is scored');
      expect(find.text('That’s it'), findsOneWidget);
      expect(await tester.runAsync(rig.savedAttempts), hasLength(1));
    });

    testWidgets('Cancel still throws the listen away', (tester) async {
      final rig = Rig(reply: fixture(_goodFixture));
      await rig.open(tester);
      await rig.tapSpeak(tester);
      await rig.feed(tester, _loud, 300);

      await tester.tap(find.text('Cancel'));
      await rig.settle(tester);
      expect(rig.mic.open, isFalse);
      expect(rig.sent, isEmpty);
      expect(find.text('That’s it'), findsNothing);
    });
  });
}
