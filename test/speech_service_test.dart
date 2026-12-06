// Pins SpeechService's waits and its listen life cycle.
//
//   * The speak wait (PIN-15): SpeechService.speak waits for the voice for at most
//     SpeechService.speakWait, and that one named constant is the only place the wait is set.
//   * speakAndWait completes on the voice's completion handler, at SpeechService.speakAndWaitCap
//     when no handler comes, at once on stopSpeaking, at once when speak() fails, and when a
//     second speakAndWait replaces it. A stopSpeaking still in flight releases only the waiter
//     it was called on, never one that began during its platform stop.
//   * cancel() completes the pending listenOnce with an empty, unverified result, the attempt
//     token keeps a cancelled listen from stopping a newer one, a cancelled listen's late
//     result never completes the newer one, and a cancel while the permission prompt is
//     pending never opens the recogniser.
//   * A cancel that lands while the level tap is starting never opens the recogniser, and a
//     stale listen that finishes while a newer listen is open never zeroes its level. The web
//     tap-stop half of that finally guard (`_pending == null`) has no fixture: MicLevelTap is
//     built inside the service and its non-web stub is a no-op.
//   * A recogniser error ends the listen at once and reads as a plain sentence, never a raw code.
//   * The end rule (#88, plan 2026-11-30 Task 9): a listen ends a silence after speech, never
//     on silence before it, and at the cap. A no-speech error before speech opens the
//     recogniser again. With no final result after the stop, the words so far are judged.
//   * The same rule on the real plugin (FakeSttPlatform): the plugin cancels after its error
//     callback when `cancelOnError` is set, and Android marks every error permanent. The
//     reopened listen must stay open and its words must reach the judge, and any other
//     error must still close the recogniser.
//   * The speech-only kanji form:頭が痛いんです matches あたまが いたいんです through the lesson
//     file's `jp_speech`, and is only close without it.
//   * The same on the published course files: the headache card (L17_29 of jp_lessons.json)
//     judges 頭が痛いです correct through its `speech` forms, with either word in kana, and
//     the #88 example of jp_grammar.json judges 頭が痛いんです correct. The repo holds no
//     real course, so this group runs only where JP_COURSE_DIR names one (backstop 6).
//     judge() tries every form for an exact match before any overlap.
//
// The service runs on fake engines (SpeechService.withEngines), so no platform channel is used.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/speech_service.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:speech_to_text/speech_to_text.dart' show SpeechToText;
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

import 'course_fixture.dart'
    show kTestCourseDir, realCourseDir, skipWithoutRealCourse;

const _servicePath =
    'lib/components/pages/quiet_room_practice/speech_service.dart';
const _drillPath =
    'lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart';

/// A recogniser the test drives by hand.
class FakeStt implements SttEngine {
  bool initialised = true;
  int listens = 0;
  int stops = 0;
  int cancels = 0;
  bool _listening = false;

  /// Every listen's final-result callback, oldest first, so a test can deliver an old
  /// listen's result while a newer listen is pending.
  final List<void Function(List<String>)> _onFinals = [];
  void Function(String)? _onError;

  /// Runs at the top of [listen], so a test can read state at the moment the mic opens.
  void Function()? onListen;

  /// The newest listen's level callback, so a test can feed the platform's sound level.
  void Function(double)? onLevel;

  /// When set, [listen] holds after its bookkeeping until the test completes it, as a
  /// platform listen that has not yet returned.
  Completer<void>? listenGate;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initialize({required void Function(String code) onError}) async {
    _onError = onError;
    return initialised;
  }

  /// Every listen's partial-result callback, oldest first.
  final List<void Function(List<String>)> _onPartials = [];

  /// The newest listen's cap, as the service passed it.
  Duration? listenFor;

  @override
  Future<void> listen({
    required Duration listenFor,
    required void Function(List<String> alternates) onPartial,
    required void Function(List<String> alternates) onFinal,
    required void Function(double raw) onLevel,
  }) async {
    onListen?.call();
    listens++;
    _listening = true;
    this.listenFor = listenFor;
    _onPartials.add(onPartial);
    _onFinals.add(onFinal);
    this.onLevel = onLevel;
    final g = listenGate;
    if (g != null) await g.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    _listening = false;
  }

  /// When set, [cancel] fails with it after it counts itself.
  Object? cancelError;

  @override
  Future<void> cancel() async {
    cancels++;
    _listening = false;
    final e = cancelError;
    if (e != null) throw e;
  }

  /// The recogniser's final result for the newest listen, as it arrives from the platform.
  void hear(List<String> alternates) {
    if (_onFinals.isNotEmpty) _onFinals.last(alternates);
  }

  /// A partial result for the newest listen: the words heard so far, which is speech.
  void partial(List<String> alternates) {
    if (_onPartials.isNotEmpty) _onPartials.last(alternates);
  }

  /// The final result of the listen at [index] (0 is the first listen this engine saw),
  /// delivered even when a newer listen has since opened.
  void hearFrom(int index, List<String> alternates) =>
      _onFinals[index](alternates);

  /// A platform error, as speech_to_text reports it.
  void fail(String code) {
    _listening = false;
    _onError?.call(code);
  }
}

/// The platform under the real speech_to_text plugin, as the Android side behaves. The
/// plugin's own Dart code runs over it, so its error-then-cancel order is the real one.
class FakeSttPlatform extends SpeechToTextPlatform {
  /// Every listen, stop and cancel the plugin sent, oldest first.
  final List<String> calls = [];

  /// Whether a recogniser session is open. An error, a stop and a cancel each close it.
  bool open = false;

  /// The newest listen's options, as the plugin passed them.
  SpeechListenOptions? options;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> initialize(
          {debugLogging = false, List<SpeechConfigOption>? options}) async =>
      true;

  @override
  Future<bool> listen(
      {String? localeId,
      partialResults = true,
      onDevice = false,
      int listenMode = 0,
      sampleRate = 0,
      SpeechListenOptions? options}) async {
    calls.add('listen');
    open = true;
    this.options = options;
    return true;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    open = false;
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
    open = false;
  }

  /// A recogniser error as Android sends it: the session is over, and the error is marked
  /// permanent whatever its code.
  void error(String code) {
    open = false;
    onError?.call(jsonEncode({'errorMsg': code, 'permanent': true}));
  }

  /// A partial result. A closed session delivers nothing.
  void partial(String words) {
    if (!open) return;
    onTextRecognition?.call(jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': 0.9}
      ],
      'resultType': 0,
    }));
  }
}

/// A voice that finishes only when the test says so.
class FakeTts implements TtsEngine {
  FakeTts({this.hasJapanese = true});
  final bool hasJapanese;
  final List<String> spoken = [];
  int stops = 0;
  void Function()? _onDone;

  /// When set, [speak] fails with it instead of speaking.
  Object? speakError;

  /// When set, [stop] holds until the test completes it, as a platform stop takes time.
  Completer<void>? stopGate;

  @override
  set onDone(void Function()? f) => _onDone = f;

  @override
  Future<void> configure() async {}

  @override
  Future<List<Map<String, String>>> voices() async => [
        {'name': 'en-us-x', 'locale': 'en-US'},
        if (hasJapanese) {'name': 'ja-jp-x', 'locale': 'ja-JP'},
      ];

  @override
  Future<List<String>> languages() async => const ['en-US'];

  @override
  Future<void> use(Map<String, String> voice) async {}

  @override
  Future<void> speak(String text) async {
    final e = speakError;
    if (e != null) throw e;
    spoken.add(text);
  }

  /// When set, [stop] fails with it after it counts itself.
  Object? stopError;

  @override
  Future<void> stop() async {
    stops++;
    final gate = stopGate;
    if (gate != null) await gate.future;
    final e = stopError;
    if (e != null) throw e;
  }

  /// The platform's completion handler.
  void finish() => _onDone?.call();
}

/// Lets the service's awaits run.
Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('speak wait', () {
    test('is capped at 3 seconds', () {
      expect(SpeechService.speakWait, const Duration(seconds: 3));
    });

    test('speak() times out on the named constant, not a literal', () {
      final src = File(_servicePath).readAsStringSync();
      final speakBody = src.substring(src.indexOf('Future<String?> speak('),
          src.indexOf('Future<List<String>> voices('));
      expect(speakBody, contains('.timeout(speakWait'));
      expect(
          RegExp(r'\.timeout\(\s*const Duration').hasMatch(speakBody), isFalse);
    });

    test('no comment in the service or the drill names the old wait', () {
      final old = RegExp(r'\b(4|four)[- ]?(s|sec|second|seconds)\b',
          caseSensitive: false);
      for (final path in [_servicePath, _drillPath]) {
        final src = File(path).readAsStringSync();
        expect(old.hasMatch(src), isFalse, reason: path);
        expect(src.contains('seconds: 4'), isFalse, reason: path);
      }
    });
  });

  group('speakAndWait', () {
    test('completes on the completion handler, not before', () async {
      final tts = FakeTts();
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      var done = false;
      final f = s.speakAndWait('ほん').then((e) {
        done = true;
        return e;
      });
      await settle();
      expect(tts.spoken, ['ほん']);
      expect(done, isFalse, reason: 'the voice has not finished');
      tts.finish();
      expect(await f, isNull);
      expect(done, isTrue);
    });

    test('completes at the cap when no handler comes', () {
      fakeAsync((async) {
        final tts = FakeTts();
        final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
        var done = false;
        s.speakAndWait('ほん').then((_) => done = true);
        async.flushMicrotasks();
        async.elapse(
            SpeechService.speakAndWaitCap - const Duration(milliseconds: 1));
        expect(done, isFalse);
        async.elapse(const Duration(milliseconds: 2));
        expect(done, isTrue);
      });
    });

    test('completes when the voice is stopped', () async {
      final tts = FakeTts();
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      var done = false;
      s.speakAndWait('ほん').then((_) => done = true);
      await settle();
      await s.stopSpeaking();
      await settle();
      expect(tts.stops, 1);
      expect(done, isTrue);
    });

    test('a stop in flight releases only the waiter it was called on',
        () async {
      final tts = FakeTts();
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      var firstDone = false;
      var secondDone = false;
      s.speakAndWait('ほん').then((_) => firstDone = true);
      await settle();
      expect(firstDone, isFalse);

      // The platform stop takes time. Not awaited: the lifecycle callers do not await it.
      tts.stopGate = Completer<void>();
      unawaited(s.stopSpeaking());
      await settle();
      expect(tts.stops, 1);
      s.speakAndWait('じしょ').then((_) => secondDone = true);
      await settle();
      expect(firstDone, isTrue, reason: 'the newer utterance replaces it');
      expect(secondDone, isFalse);

      tts.stopGate!.complete();
      await settle();
      expect(secondDone, isFalse,
          reason: 'the stop was called before this utterance began');
      tts.finish();
      await settle();
      expect(secondDone, isTrue);
    });

    test('a stop in flight with no waiter releases nothing', () async {
      final tts = FakeTts();
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      tts.stopGate = Completer<void>();
      unawaited(s.stopSpeaking());
      await settle();
      expect(tts.stops, 1);
      var done = false;
      s.speakAndWait('ほん').then((_) => done = true);
      await settle();
      expect(done, isFalse);

      tts.stopGate!.complete();
      await settle();
      expect(done, isFalse,
          reason: 'no utterance was playing when the stop began');
      tts.finish();
      await settle();
      expect(done, isTrue);
    });

    test('says why when there is no Japanese voice', () async {
      final s = SpeechService.withEngines(
          stt: FakeStt(), tts: FakeTts(hasJapanese: false));
      expect(await s.speakAndWait('ほん'), startsWith('No Japanese voice'));
    });

    test('completes at once when speak() fails, not at the cap', () {
      fakeAsync((async) {
        final tts = FakeTts()..speakError = StateError('no voice');
        final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
        var done = false;
        s.speakAndWait('ほん').then((_) => done = true);
        async.flushMicrotasks();
        async.elapse(const Duration(milliseconds: 1));
        expect(done, isTrue,
            reason: 'a failed voice must not hold the drill for the cap');
        expect(async.elapsed, lessThan(SpeechService.speakAndWaitCap));
      });
    });

    test('a second speakAndWait releases the first waiter', () async {
      final tts = FakeTts();
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      var firstDone = false;
      var secondDone = false;
      s.speakAndWait('ほん').then((_) => firstDone = true);
      await settle();
      expect(firstDone, isFalse);
      s.speakAndWait('じしょ').then((_) => secondDone = true);
      await settle();
      expect(firstDone, isTrue, reason: 'the newer utterance replaces it');
      expect(secondDone, isFalse, reason: 'the newer voice is still playing');
      tts.finish();
      await settle();
      expect(secondDone, isTrue);
    });
  });

  group('listenOnce', () {
    test('judges the final result and stops the recogniser', () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final f = s.listenOnce(expectedKana: 'ほん');
      await settle();
      expect(stt.isListening, isTrue);
      stt.hear(['ほん']);
      final r = await f;
      expect(r.judgement, Judgement.correct);
      expect(r.heard, 'ほん');
      expect(stt.stops, 1);
    });

    test('cancel() completes the pending listen at once, empty and unverified',
        () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      var finished = false;
      final f = s.listenOnce(expectedKana: 'ほん').then((r) {
        finished = true;
        return r;
      });
      await settle();
      await s.cancel();
      await settle();
      expect(finished, isTrue,
          reason: 'Stop must not leave the listen in flight');
      final r = await f;
      expect(r.heard, '');
      expect(r.judgement, Judgement.unverified);
      expect(stt.cancels, 1);
    });

    test('a cancelled listen never stops a newer one', () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final first = s.listenOnce(expectedKana: 'ほん');
      await settle();
      await s.cancel();
      final second = s.listenOnce(expectedKana: 'じしょ');
      await settle();
      expect((await first).judgement, Judgement.unverified);
      expect(stt.stops, 0, reason: 'the late stop belongs to the old attempt');
      expect(stt.isListening, isTrue, reason: 'the newer listen is still open');
      stt.hear(['じしょ']);
      expect((await second).judgement, Judgement.correct);
      expect(stt.stops, 1);
    });

    test('a result after cancel is dropped', () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final f = s.listenOnce(expectedKana: 'ほん');
      await settle();
      await s.cancel();
      stt.hear(['ほん']);
      expect((await f).judgement, Judgement.unverified);
    });

    test('a cancel during the permission prompt never opens the recogniser',
        () async {
      final gate = Completer<bool>();
      final stt = FakeStt();
      final s = SpeechService.withEngines(
          stt: stt, tts: FakeTts(), micPermission: () => gate.future);
      final f = s.listenOnce(expectedKana: 'ほん');
      await settle();
      await s.cancel();
      gate.complete(true);
      final r = await f.timeout(const Duration(seconds: 1));
      expect(r.judgement, Judgement.unverified);
      expect(r.heard, '');
      expect(stt.listens, 0);
    });

    test('a cancel during the permission prompt leaves a newer listen free',
        () async {
      final gate = Completer<bool>();
      final stt = FakeStt();
      final s = SpeechService.withEngines(
          stt: stt, tts: FakeTts(), micPermission: () => gate.future);
      final first = s.listenOnce(expectedKana: 'ほん');
      await settle();
      await s.cancel();
      final second = s.listenOnce(expectedKana: 'じしょ');
      await settle();
      gate.complete(true);
      final r = await first.timeout(const Duration(seconds: 1));
      expect(r.judgement, Judgement.unverified);
      await settle();
      expect(stt.listens, 1, reason: 'only the newer listen opens the mic');
      expect(stt.isListening, isTrue);
      stt.hear(['じしょ']);
      expect((await second).judgement, Judgement.correct);
      expect(stt.stops, 1);
    });

    test('a cancel while the level tap starts never opens the recogniser',
        () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final first = s.listenOnce(expectedKana: 'ほん');
      await settle();
      stt.hear(['ほん']);
      await first;
      // A nonzero level, so the reset at the top of the next listen is a change the
      // listener sees. listenOnce zeroes the level after it takes the pending slot and
      // before the tap starts, so a cancel from that notification lands in the window
      // between the tap start and the listen.
      stt.onLevel!(5);
      expect(s.level.value, greaterThan(0));
      s.level.addListener(() {
        if (s.level.value == 0) unawaited(s.cancel());
      });
      final second = s.listenOnce(expectedKana: 'じしょ');
      final r = await second.timeout(const Duration(seconds: 1));
      expect(r.judgement, Judgement.unverified);
      expect(stt.listens, 1,
          reason: 'the cancelled listen never opens the mic');
    });

    test('a stale listen that finishes never zeroes a newer listen’s level',
        () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      stt.listenGate = Completer<void>();
      final gate = stt.listenGate!;
      final first = s.listenOnce(expectedKana: 'ほん');
      await settle(); // held inside _stt.listen
      await s.cancel();
      stt.listenGate = null;
      final second = s.listenOnce(expectedKana: 'じしょ');
      await settle();
      stt.onLevel!(5);
      expect(s.level.value, greaterThan(0));

      // The platform returns the first listen, so its finally runs while the newer listen
      // owns the level.
      gate.complete();
      await settle();
      expect((await first).judgement, Judgement.unverified);
      expect(s.level.value, greaterThan(0),
          reason: 'the stale listen must leave the newer level alone');
      stt.hear(['じしょ']);
      expect((await second).judgement, Judgement.correct);
      expect(s.level.value, 0,
          reason: 'the listen that owns the level resets it');
    });

    test('an old listen’s late result never completes a newer listen',
        () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final first = s.listenOnce(expectedKana: 'ほん');
      await settle();
      await s.cancel();
      expect((await first).judgement, Judgement.unverified);
      var secondDone = false;
      final second = s.listenOnce(expectedKana: 'じしょ').then((r) {
        secondDone = true;
        return r;
      });
      await settle();
      expect(stt.listens, 2);

      // The platform delivers the first listen's result after the second opened.
      stt.hearFrom(0, ['ほん']);
      await settle();
      expect(secondDone, isFalse,
          reason: 'a stale result belongs to the cancelled listen');

      stt.hear(['じしょ']);
      final r = await second;
      expect(r.judgement, Judgement.correct);
      expect(r.heard, 'じしょ');
    });

    // A no-speech code before speech opens the recogniser again (see 'the end of a
    // listen'), so this pins the rule on an error that is no pause.
    test('a recogniser error ends the listen at once with a plain sentence',
        () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final f = s.listenOnce(expectedKana: 'ほん');
      await settle();
      stt.fail('error_network');
      final r = await f.timeout(const Duration(seconds: 1));
      expect(r.judgement, Judgement.unverified);
      expect(s.lastError, isNotNull);
      expect(s.lastError, isNot(contains('error_')));
    });

    test('no microphone permission is unverified, with the reason', () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(
          stt: stt, tts: FakeTts(), micPermission: () async => false);
      final r = await s.listenOnce(expectedKana: 'ほん');
      expect(r.judgement, Judgement.unverified);
      expect(s.lastError, contains('Microphone permission'));
      expect(stt.listens, 0);
    });
  });

  group('the end of a listen (#88, plan 2026-11-30 Task 9)', () {
    const kana = 'あたまが いたいんです';

    /// Starts a listen under [async] and returns a reader for its result, null while it runs.
    SpeechResult? Function() start(FakeAsync async, SpeechService s,
        {List<String> kanjiForms = const []}) {
      SpeechResult? result;
      s
          .listenOnce(expectedKana: kana, kanjiForms: kanjiForms)
          .then((r) => result = r);
      async.flushMicrotasks();
      return () => result;
    }

    test('the recogniser gets the cap and no pause rule of its own', () {
      expect(SpeechService.silenceAfterSpeech, const Duration(seconds: 3));
      expect(SpeechService.listenCap, const Duration(seconds: 20));
      final src = File(_servicePath).readAsStringSync();
      expect(src.contains('pauseFor:'), isFalse,
          reason: 'the plugin pause clock starts before speech');
      fakeAsync((async) {
        final stt = FakeStt();
        final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
        start(async, s);
        expect(stt.listenFor, SpeechService.listenCap);
      });
    });

    test('silence before speech never ends the listen', () {
      fakeAsync((async) {
        final stt = FakeStt();
        final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
        final result = start(async, s);
        async.elapse(const Duration(seconds: 15));
        expect(result(), isNull, reason: 'no speech yet, so still listening');
        expect(stt.stops, 0);

        stt.partial(['あたまが']);
        async.elapse(const Duration(seconds: 2));
        stt.partial(['あたまがいたいんです']);
        async.elapse(SpeechService.silenceAfterSpeech -
            const Duration(milliseconds: 100));
        expect(stt.stops, 0, reason: 'each new word restarts the wait');

        async.elapse(const Duration(milliseconds: 200));
        expect(stt.stops, 1, reason: 'a silence after speech ends it');
        stt.hear(['あたまがいたいんです']);
        async.flushMicrotasks();
        expect(result()!.judgement, Judgement.correct);
        expect(stt.stops, 1, reason: 'one stop asks for the final result');
      });
    });

    test('with no final result after the stop, the words so far are judged',
        () {
      fakeAsync((async) {
        final stt = FakeStt();
        final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
        final result = start(async, s);
        stt.partial(['あたまがいたいんです']);
        async.elapse(SpeechService.silenceAfterSpeech);
        expect(stt.stops, 1);
        expect(result(), isNull);
        async.elapse(SpeechService.finalGrace);
        expect(result()!.heard, 'あたまがいたいんです');
        expect(result()!.judgement, Judgement.correct);
      });
    });

    test('a no-speech error before speech opens the recogniser again', () {
      for (final code in [
        'error_speech_timeout',
        'error_no_match',
        'no-speech'
      ]) {
        fakeAsync((async) {
          final stt = FakeStt();
          final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
          final result = start(async, s);
          async.elapse(const Duration(seconds: 5));
          stt.fail(code);
          async.flushMicrotasks();
          expect(result(), isNull, reason: code);
          expect(stt.listens, 2, reason: code);
          expect(s.lastError, isNull, reason: code);

          stt.partial(['あたまが いたいんです']);
          stt.hear(['あたまが いたいんです']);
          async.flushMicrotasks();
          expect(result()!.judgement, Judgement.correct, reason: code);
        });
      }
    });

    test('a no-speech error after speech ends the listen on the words heard',
        () {
      fakeAsync((async) {
        final stt = FakeStt();
        final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
        final result = start(async, s);
        stt.partial(['あたま']);
        stt.fail('error_no_match');
        async.flushMicrotasks();
        expect(result()!.heard, 'あたま');
        expect(result()!.judgement, Judgement.close);
        expect(stt.listens, 1);
        expect(s.lastError, isNull, reason: 'the words were judged');
      });
    });

    // The end() promise: an error in place of the final result keeps the partial words.
    group('an error after speech keeps the words heard so far', () {
      SpeechResult? Function() listen(FakeAsync async, SpeechService s) {
        SpeechResult? result;
        s.listenOnce(expectedKana: 'たべます').then((r) => result = r);
        async.flushMicrotasks();
        return () => result;
      }

      for (final code in ['error_no_match', 'error_network']) {
        test('$code while listening', () {
          fakeAsync((async) {
            final stt = FakeStt();
            final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
            final result = listen(async, s);
            stt.partial(['たべます']);
            stt.fail(code);
            async.flushMicrotasks();
            expect(result()!.heard, 'たべます');
            expect(result()!.judgement, Judgement.correct);
            expect(s.lastError, isNull);
          });
        });

        test('$code in answer to the stop, inside the final grace', () {
          fakeAsync((async) {
            final stt = FakeStt();
            final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
            final result = listen(async, s);
            stt.partial(['たべます']);
            async.elapse(SpeechService.silenceAfterSpeech);
            expect(stt.stops, 1);
            expect(result(), isNull);
            stt.fail(code);
            async.flushMicrotasks();
            expect(result()!.heard, 'たべます');
            expect(result()!.judgement, Judgement.correct);
          });
        });
      }

      test('a language error drops them and reports the error', () {
        fakeAsync((async) {
          final stt = FakeStt();
          final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
          final result = listen(async, s);
          stt.partial(['たべます']);
          stt.fail('error_language_not_supported');
          async.flushMicrotasks();
          expect(result()!.heard, '');
          expect(result()!.judgement, Judgement.unverified);
          expect(s.lastError, isNotNull);
        });
      });
    });

    group('on the real plugin', () {
      late SpeechToTextPlatform realPlatform;
      late FakeSttPlatform platform;

      setUp(() {
        realPlatform = SpeechToTextPlatform.instance;
        platform = FakeSttPlatform();
        SpeechToTextPlatform.instance = platform;
      });

      tearDown(() => SpeechToTextPlatform.instance = realPlatform);

      // A plugin of its own for each listen: the app's one keeps its first error listener.
      SpeechService service() => SpeechService.withEngines(
          stt: pluginSttEngine(SpeechToText.withMethodChannel()),
          tts: FakeTts());

      test('a no-speech error before speech leaves the reopened listen open',
          () {
        for (final code in [
          'error_speech_timeout',
          'error_no_match',
          'no-speech'
        ]) {
          fakeAsync((async) {
            platform
              ..calls.clear()
              ..open = false;
            final s = service();
            final result = start(async, s);
            expect(platform.calls, ['listen'], reason: code);
            async.elapse(const Duration(seconds: 5));

            platform.error(code);
            async.flushMicrotasks();
            expect(platform.calls, ['listen', 'listen'],
                reason: '$code: nothing may cancel the reopened listen');
            expect(platform.open, isTrue, reason: code);
            expect(result(), isNull, reason: code);
            expect(s.lastError, isNull, reason: code);

            // The learner speaks only now. The words must reach the judge.
            platform.partial('あたまが いたいんです');
            async.elapse(SpeechService.silenceAfterSpeech);
            expect(platform.calls, ['listen', 'listen', 'stop'], reason: code);
            async.elapse(SpeechService.finalGrace);
            expect(result()!.heard, 'あたまが いたいんです', reason: code);
            expect(result()!.judgement, Judgement.correct, reason: code);
          });
        }
      });

      test('a second no-speech error before speech reopens again', () {
        fakeAsync((async) {
          final s = service();
          final result = start(async, s);
          platform.error('error_speech_timeout');
          async.flushMicrotasks();
          async.elapse(const Duration(seconds: 5));
          platform.error('error_no_match');
          async.flushMicrotasks();
          expect(platform.calls, ['listen', 'listen', 'listen']);
          expect(platform.open, isTrue);
          expect(result(), isNull);
        });
      });

      test('reopens in one listen never cut the next listen short of the cap',
          () {
        fakeAsync((async) {
          final s = service();
          // Listen A: two no-speech errors before speech, then speech and a stop.
          final first = start(async, s);
          async.elapse(const Duration(seconds: 2));
          platform.error('error_speech_timeout');
          async.flushMicrotasks();
          async.elapse(const Duration(seconds: 2));
          platform.error('error_no_match');
          async.flushMicrotasks();
          async.elapse(const Duration(seconds: 1));
          platform.partial('あたまが いたいんです');
          async.elapse(SpeechService.silenceAfterSpeech);
          async.elapse(SpeechService.finalGrace);
          expect(first()!.judgement, Judgement.correct);
          expect(platform.calls, ['listen', 'listen', 'listen', 'stop']);
          expect(platform.options!.listenFor, isNull,
              reason: 'the service cap owns the end of a listen');

          // Listen B on the same plugin, before listen A's 20 s would have run out.
          platform.calls.clear();
          final second = start(async, s);
          expect(platform.calls, ['listen']);
          async.elapse(
              SpeechService.listenCap - const Duration(milliseconds: 100));
          expect(platform.calls, ['listen'],
              reason: 'no timer from listen A may stop listen B');
          expect(platform.open, isTrue);
          expect(second(), isNull);

          async.elapse(const Duration(milliseconds: 200));
          expect(second()!.judgement, Judgement.unverified,
              reason: 'the service cap still ends listen B');
        });
      });

      test('the plugin is told not to cancel on an error', () {
        fakeAsync((async) {
          start(async, service());
          expect(platform.options!.cancelOnError, isFalse);
        });
      });

      test('any other error ends the listen and closes the recogniser', () {
        fakeAsync((async) {
          final s = service();
          final result = start(async, s);
          platform.error('error_network');
          async.flushMicrotasks();
          expect(result()!.judgement, Judgement.unverified);
          expect(s.lastError, isNotNull);
          expect(platform.calls, ['listen', 'stop'],
              reason: 'the service closes the recogniser, not the plugin');
          expect(s.isListening, isFalse);
        });
      });

      test('a no-speech error after speech ends the listen and closes it', () {
        fakeAsync((async) {
          final s = service();
          final result = start(async, s);
          platform.partial('あたま');
          platform.error('error_no_match');
          async.flushMicrotasks();
          expect(result()!.heard, 'あたま');
          expect(result()!.judgement, Judgement.close);
          expect(platform.calls, ['listen', 'stop']);
          expect(s.isListening, isFalse);
        });
      });

      test('the reopened listen still ends at the cap, and closes', () {
        fakeAsync((async) {
          final s = service();
          final result = start(async, s);
          async.elapse(const Duration(seconds: 5));
          platform.error('error_speech_timeout');
          async.flushMicrotasks();
          async.elapse(SpeechService.listenCap -
              const Duration(seconds: 5, milliseconds: 100));
          expect(result(), isNull);
          async.elapse(const Duration(milliseconds: 200));
          expect(result()!.judgement, Judgement.unverified);
          expect(platform.open, isFalse);
          expect(s.isListening, isFalse);
        });
      });
    });

    test('the cap ends a listen that heard nothing, unverified', () {
      fakeAsync((async) {
        final stt = FakeStt();
        final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
        final result = start(async, s);
        async.elapse(
            SpeechService.listenCap - const Duration(milliseconds: 100));
        expect(result(), isNull);
        async.elapse(const Duration(milliseconds: 200));
        expect(result()!.judgement, Judgement.unverified);
        expect(result()!.heard, '');
        expect(stt.stops, 1, reason: 'the microphone closes');
      });
    });

    test('the cap ends a listen mid-speech on its words', () {
      fakeAsync((async) {
        final stt = FakeStt();
        final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
        final result = start(async, s);
        for (var i = 0; i < 25 && stt.stops == 0; i++) {
          stt.partial(['あたまが' * (i + 1)]);
          async.elapse(const Duration(seconds: 1));
        }
        expect(stt.stops, 1);
        expect(async.elapsed, SpeechService.listenCap);
        async.elapse(SpeechService.finalGrace);
        expect(result()!.heard, startsWith('あたまが'));
      });
    });
  });

  group('the speech-only kanji form (#88, plan 2026-11-30 Task 9)', () {
    // A made-up lesson row, as jp_grammar.json carries it (pipeline/jp/publish.py).
    final example = GrammarExample.fromJson(const {
      'jp': 'あたまが いたいんです。',
      'en': 'I have a headache.',
      'jp_ruby': 'あたまが いたいんです。',
      'jp_speech': '頭{あたま}が 痛{いた}いんです。',
    });

    test('頭が痛いんです matches あたまが いたいんです through it', () {
      expect(example.speechForms, ['頭が 痛いんです。']);
      expect(
          SpeechService.judge('頭が痛いんです', example.jp,
              kanjiForms: example.speechForms),
          Judgement.correct);
    });

    test('without it the same transcript is only close', () {
      expect(SpeechService.judge('頭が痛いんです', example.jp), Judgement.close);
    });

    test('judge() reads a form that keeps its readings', () {
      expect(
          SpeechService.judge('頭が痛いんです', example.jp,
              kanjiForms: [example.speech!]),
          Judgement.correct);
    });

    test('a listen judges the kanji transcript correct with it', () async {
      final stt = FakeStt();
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      final f = s.listenOnce(
          expectedKana: example.jp, kanjiForms: example.speechForms);
      await settle();
      stt.hear(['頭が痛いんです']);
      final r = await f;
      expect(r.heard, '頭が痛いんです');
      expect(r.judgement, Judgement.correct);
    });

    test('a practice item carries the form of its whole sentence', () {
      final item = PracticeItem.fromJson(const {
        'kind': 'fill',
        'prompt': 'あたまが ＿＿んです。',
        'answer': 'いたい',
        'sentence_speech': '頭{あたま}が 痛{いた}いんです。',
      });
      expect(item.speechForms, ['頭が 痛いんです。']);
    });

    test('forms joined with ／ split, and none gives none', () {
      expect(speechKanjiForms('頭{あたま}が いたい／歯{は}が いたい'), ['頭が いたい', '歯が いたい']);
      expect(speechKanjiForms(null), isEmpty);
      expect(speechKanjiForms(' '), isEmpty);
      expect(GrammarExample.fromJson(const {'jp': 'ほん'}).speechForms, isEmpty);
    });
  });

  group('the speech-only kanji forms of the published course (#88)', () {
    // The real course files, read from disk: a form that only a made-up row carries fails
    // here. The repo holds no real course (D4), so the group runs only where JP_COURSE_DIR
    // names the folder publish.py writes, and is skipped elsewhere (backstop 6).
    Map<String, dynamic> published(String name) =>
        json.decode(File('$realCourseDir/$name').readAsStringSync())
            as Map<String, dynamic>;

    JpWord word(String id) =>
        JpLessonsDoc.fromJson(published('jp_lessons.json'))
            .words
            .firstWhere((w) => w.id == id);

    Judgement heard(JpWord w, String transcript) =>
        SpeechService.judge(transcript, w.kana, kanjiForms: w.kanjiForms);

    test('the headache card: 頭が痛いです is correct', () {
      final w = word('L17_29');
      expect(w.kana, 'いたいです');
      expect(w.context, 'あたまが');
      expect(w.kanji, isEmpty, reason: 'the word file lists no spelling');
      expect(w.speech, ['頭{あたま}が 痛{いた}いです', '痛{いた}いです']);
      expect(heard(w, '頭が痛いです'), Judgement.correct);
      expect(heard(w, '頭が痛いです。'), Judgement.correct);
    });

    test('the card alone, 痛いです, is correct though the longer form holds it',
        () {
      expect(heard(word('L17_29'), '痛いです'), Judgement.correct);
    });

    test('a recognizer may write either word in kana', () {
      final w = word('L17_29');
      expect(heard(w, '頭がいたいです'), Judgement.correct);
      expect(heard(w, 'あたまが痛いです'), Judgement.correct);
      expect(heard(w, 'あたまがいたいです'), Judgement.correct);
      expect(heard(w, 'いたいです'), Judgement.correct);
    });

    test('the stomachache card takes its own context, not the headache', () {
      final w = word('L17_28');
      expect(heard(w, 'お腹が痛いです'), Judgement.correct);
      expect(heard(w, 'おなかが痛いです'), Judgement.correct);
      // Another body part holds the card's word and more: close, never correct.
      expect(heard(w, '頭が痛いです'), Judgement.close);
      expect(heard(word('L17_29'), '足が痛いです'), Judgement.close);
      expect(heard(word('L17_29'), 'あしがいたいです'), Judgement.close);
    });

    test('without its speech forms the headache card cannot check 頭が痛いです', () {
      final w = word('L17_29');
      expect(SpeechService.judge('頭が痛いです', w.kana, kanjiForms: w.kanji),
          Judgement.unverified);
    });

    test('a card with only a context form still takes its own kana', () {
      // The phone-call card lists no word-alone form, and its one form holds its kana.
      final w = word('L07_08');
      expect(w.kana, 'かけます');
      expect(w.context, 'でんわを');
      expect(w.kanji, isEmpty);
      expect(w.speech, ['電話{でんわ}を かけます']);
      expect(heard(w, 'かけます'), Judgement.correct);
      expect(heard(w, 'かけます。'), Judgement.correct);
      expect(heard(w, '電話をかけます'), Judgement.correct);
      expect(heard(w, 'でんわをかけます'), Judgement.correct);
      // Less than the card's kana is still an overlap with the form.
      expect(heard(w, 'かけ'), Judgement.close);
    });

    test('every published word takes its own kana as correct', () {
      final words = JpLessonsDoc.fromJson(published('jp_lessons.json')).words;
      final contextOnly = <String>[];
      for (final w in words) {
        expect(heard(w, w.kana), Judgement.correct, reason: w.id);
        final surfaces = [
          for (final f in w.kanjiForms)
            f.replaceAll(RegExp(r'\{[^{}]*\}|\s'), ''),
        ];
        final kana = w.kana.replaceAll(RegExp(r'\s'), '');
        if (surfaces.any((s) => s != kana && s.contains(kana))) {
          contextOnly.add(w.id);
        }
      }
      // The cards whose forms all hold the kana and more: the overlap pass alone would
      // call their own kana close. The list is not empty, so the loop above meets the case.
      expect(
          contextOnly,
          containsAll(const [
            'L07_08',
            'L13_04',
            'L14_08',
            'L17_13',
            'L22_03',
            'L26_16',
            'L27_04',
            'L32_12',
          ]));
    });

    test('the map the practice screen holds gives the same forms', () {
      final w = word('L17_29');
      expect(wordKanjiForms(w.toJson()), w.kanjiForms);
      expect(w.kanjiForms, w.speech);
      final book = word('L02_00');
      expect(book.speech, isEmpty);
      expect(book.kanjiForms, book.kanji);
      expect(book.kanji, isNotEmpty);
      expect(wordKanjiForms(const {'kana': 'ほん'}), isEmpty);
      expect(
          wordKanjiForms(const {
            'kanji': ['本'],
            'speech': ['本{ほん}を よみます']
          }),
          ['本', '本{ほん}を よみます']);
    });

    test('the #88 sentence: 頭が痛いんです is correct', () {
      final doc = JpGrammarDoc.fromJson(published('jp_grammar.json'));
      final examples = [
        for (final l in doc.lessons)
          for (final p in l.points)
            for (final e in p.examples)
              if (e.jp == 'あたまが いたいんです。') e,
      ];
      expect(examples, isNotEmpty);
      for (final e in examples) {
        expect(e.speech, '頭{あたま}が 痛{いた}いんです。');
        expect(SpeechService.judge('頭が痛いんです', e.jp, kanjiForms: e.speechForms),
            Judgement.correct);
      }
    });
  }, skip: skipWithoutRealCourse);

  group('the speech-only kanji forms of the test course', () {
    // The made-up course every CI run holds: the real-course group above is skipped where
    // JP_COURSE_DIR names no folder, so these checks keep its general properties in CI.
    Judgement heard(JpWord w, String transcript) =>
        SpeechService.judge(transcript, w.kana, kanjiForms: w.kanjiForms);

    test('the map the practice screen holds gives kanji, then speech forms',
        () {
      expect(wordKanjiForms(const {'kana': 'ほん'}), isEmpty);
      expect(
          wordKanjiForms(const {
            'kanji': ['本'],
            'speech': ['本{ほん}を よみます']
          }),
          ['本', '本{ほん}を よみます']);
    });

    test('every test-course word takes its own kana as correct', () {
      final words = JpLessonsDoc.fromJson(json.decode(
                  File('$kTestCourseDir/jp_lessons.json').readAsStringSync())
              as Map<String, dynamic>)
          .words;
      expect(words, isNotEmpty);
      final contextOnly = <String>[];
      for (final w in words) {
        expect(heard(w, w.kana), Judgement.correct, reason: w.id);
        final surfaces = [
          for (final f in w.kanjiForms)
            f.replaceAll(RegExp(r'\{[^{}]*\}|\s'), ''),
        ];
        final kana = w.kana.replaceAll(RegExp(r'\s'), '');
        if (surfaces.any((s) => s != kana && s.contains(kana))) {
          contextOnly.add(w.id);
        }
      }
      // The made-up かけます card: its one form holds its kana and more, so the loop above
      // meets the case where the overlap pass alone would call its own kana close.
      expect(contextOnly, contains('L07_03'));
    });
  });

  group('judge() over several kanji forms', () {
    test('an exact match with a later form beats an overlap with an earlier',
        () {
      expect(
          SpeechService.judge('痛いです', 'いたいです',
              kanjiForms: const ['頭が痛いです', '痛いです']),
          Judgement.correct);
      expect(
          SpeechService.judge('頭が痛いです', 'いたいです',
              kanjiForms: const ['痛いです', '頭が痛いです']),
          Judgement.correct);
    });

    test('the answer\'s own kana beats an overlap with a form that holds it',
        () {
      const withReading = ['電話{でんわ}を かけます'];
      const plain = ['電話をかけます'];
      for (final forms in [withReading, plain]) {
        expect(SpeechService.judge('かけます', 'かけます', kanjiForms: forms),
            Judgement.correct);
        // Spacing, a full stop and katakana fold away on both sides.
        expect(SpeechService.judge('かけます。', 'かけ ます', kanjiForms: forms),
            Judgement.correct);
        expect(SpeechService.judge('カケマス', 'かけます', kanjiForms: forms),
            Judgement.correct);
        expect(SpeechService.judge('電話をかけます', 'かけます', kanjiForms: forms),
            Judgement.correct);
        // Part of the kana, or the kana and more, is not the kana: the overlap stands.
        expect(SpeechService.judge('かけ', 'かけます', kanjiForms: forms),
            Judgement.close);
        expect(SpeechService.judge('をかけます', 'かけます', kanjiForms: forms),
            Judgement.close);
        // No expected kana: nothing to equal, so the overlap stands.
        expect(SpeechService.judge('かけます', '', kanjiForms: forms),
            Judgement.close);
        expect(SpeechService.judge('かけます', ' 。', kanjiForms: forms),
            Judgement.close);
      }
      // A form the kana itself holds (the mirror containment) is the same rule.
      expect(SpeechService.judge('おちゃ', 'おちゃ', kanjiForms: const ['ちゃ']),
          Judgement.correct);
      // Nothing heard is unverified whatever the kana and forms say.
      expect(SpeechService.judge(' 。', ' 。', kanjiForms: plain),
          Judgement.unverified);
      expect(SpeechService.judge('。', '', kanjiForms: plain),
          Judgement.unverified);
    });

    test('an overlap with any form is still close', () {
      expect(
          SpeechService.judge('とても痛いです', 'いたいです',
              kanjiForms: const ['頭が痛いです', '痛いです']),
          Judgement.close);
      expect(SpeechService.judge('痛い', 'いたいです', kanjiForms: const ['痛いです']),
          Judgement.close);
    });

    test('a form with no readings is matched in its kanji only', () {
      // Only the kana left in the transcript bridge to the hiragana, which is close.
      expect(
          SpeechService.judge('頭がいたいです', 'あたまがいたいです',
              kanjiForms: const ['頭が痛いです']),
          Judgement.close);
      expect(
          SpeechService.judge('頭がいたいです', 'あたまがいたいです',
              kanjiForms: const ['頭{あたま}が 痛{いた}いです']),
          Judgement.correct);
    });

    test('a reading stands only for its own kanji word', () {
      const form = ['頭{あたま}が 痛{いた}いです'];
      // The reading of another word, or a reading in the wrong place, is no match.
      expect(SpeechService.judge('頭があたまいです', 'x', kanjiForms: form),
          isNot(Judgement.correct));
      expect(SpeechService.judge('頭が痛いですね', 'x', kanjiForms: form),
          Judgement.close);
      // A bracket that follows no kanji is dropped, here as in the overlap check.
      expect(
          SpeechService.judge('あたまが痛い', 'x',
              kanjiForms: const ['あたま{x}が 痛{いた}い']),
          Judgement.correct);
      expect(SpeechService.judge('あたまが', 'x', kanjiForms: const ['あたま{x}が']),
          Judgement.correct);
      // An empty or blank form is skipped.
      expect(SpeechService.judge('猫', 'ねこ', kanjiForms: const ['', '{}', ' ']),
          Judgement.unverified);
    });
  });

  group('describeError', () {
    test('maps every raw code to a sentence without the code', () {
      for (final code in [
        'error_no_match',
        'error_speech_timeout',
        'error_network',
        'error_network_timeout',
        'error_audio',
        'error_server',
        'error_client',
        'error_permission',
        'error_insufficient_permissions',
        'error_busy',
        'error_recognizer_busy',
        'error_language_not_supported',
        'error_language_unavailable',
        'error_too_many_requests',
        'error_server_disconnected',
        'no-speech',
        'not-allowed',
        'network',
        'audio-capture',
        'aborted',
        'error_something_new',
      ]) {
        final s = SpeechService.describeError(code);
        expect(s, isNot(contains(code)), reason: code);
        expect(s, endsWith('.'), reason: code);
      }
    });

    test('names the microphone for a permission code', () {
      expect(SpeechService.describeError('error_permission'),
          contains('Microphone'));
      expect(
          SpeechService.describeError('not-allowed'), contains('Microphone'));
    });
  });

  // Every catch in the service reports through reportCaught (standards S4), and the
  // answer the caller sees does not change.
  group('caught errors reach reportCaught (S4)', () {
    late List<String> reasons;

    setUp(() {
      reasons = [];
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required reason, required fatal}) async {
        expect(fatal, isFalse);
        reasons.add(reason);
      };
    });

    tearDown(() {
      debugIsWebOverride = null;
      debugCrashRecorderOverride = null;
    });

    test('a failed speak() still says why, and is reported', () async {
      final tts = FakeTts()..speakError = StateError('no voice');
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      expect(await s.speak('ほん'), startsWith('Speech failed'));
      expect(reasons, ['speaking Japanese text']);
    });

    test('a spoken word reports nothing', () async {
      final s = SpeechService.withEngines(stt: FakeStt(), tts: FakeTts());
      expect(await s.speak('ほん'), isNull);
      expect(reasons, isEmpty);
    });

    test('a voice stop that throws still releases the waiter, and is reported',
        () async {
      final tts = FakeTts()..stopError = StateError('stop failed');
      final s = SpeechService.withEngines(stt: FakeStt(), tts: tts);
      var done = false;
      s.speakAndWait('ほん').then((_) => done = true);
      await settle();
      await s.stopSpeaking();
      await settle();
      expect(done, isTrue);
      expect(reasons, ['stopping the Japanese voice']);
    });

    test(
        'a recogniser cancel that throws still ends the listen, and is reported',
        () async {
      final stt = FakeStt()..cancelError = StateError('cancel failed');
      final s = SpeechService.withEngines(stt: stt, tts: FakeTts());
      await expectLater(s.cancel(), completes);
      expect(reasons, ['cancelling the speech recogniser']);
    });
  });
}
