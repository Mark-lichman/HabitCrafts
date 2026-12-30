// Pins the client pronunciation service (plan 2026-10-27, Task 2):
//   * PronScore (PIN-10) maps to correct / close / wrong on the named cutoffs (PIN-4);
//   * a network error, a function error, a failed sign-in or empty audio is unverified (PIN-3);
//   * listening stops by itself after silence that follows speech, never before speech and
//     never past the cap (PIN-5), and the live level streams while recording (PIN-7);
//   * the recording is 16 kHz mono 16-bit WAV (PIN-6), sent with the hiragana reference (PIN-1);
//   * the mora splitter and the syllable-to-letter mapping, with the whole-word fallback (PIN-8);
//   * the counting service of the Review session and Practice now (plan 2026-11-06, Task 5,
//     PIN-2, D10): `PronunciationService.counting` signs in through `ensureCaller` only after a
//     recording, and no microphone, a failed sign-in or no connection is unverified, never
//     wrong, so the card writes it unscored.
//   * plan 2026-11-30, Task 9: a say card whose Azure call fails, whose sign-in fails or that
//     hears only silence grades unscored (`gradeSpokenAnswer`), and the learner can play back
//     the recording of any check that heard speech, scored or not (Learning rule 6).
//   * #423: in a room with steady noise above the old -40 dBFS speech level, speech still ends
//     on the silence rule, not the cap, and noise alone below the speech ceiling runs to the
//     cap as unverified, never wrong. Noise above the ceiling counts as speech and is scored.
//     `stopListening` (the Stop button) ends a listen at once and scores what was
//     heard. The recorder asks the platform for noise suppression and echo cancellation.
//     A learner who speaks at once, below the speech ceiling, is heard when the first quiet
//     stretch shows the real room, and the silence span still starts at their last sound.
//   * #433: steady noise that a suppressor fades after the start is not speech, because a
//     steady stretch of roomWindow confirms the room, and a quiet first chunk never sets
//     the room, also when digital silence from a late-opening microphone comes before it.
//
// Every seam is faked: no microphone, no network, no Firebase.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show Grade;
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart'
    show gradeSpokenAnswer;
import 'package:habit_craft/components/pages/quiet_room_practice/anon_caller.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/pronunciation_service.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:record/record.dart' show AndroidAudioSource, AudioEncoder;

import 'support/lesson_file.dart';

const _goodFixture =
    'firebase/speech_functions/fixtures/azure-reply-L26-1-mark.json';
const _badFixture =
    'firebase/speech_functions/fixtures/azure-reply-L26-1-mark-mispronounced.json';
const _sentence = 'あたまが いたいんです。';

Object? _fixture(String path) => jsonDecode(File(path).readAsStringSync());

/// [ms] of 16 kHz mono 16-bit PCM, a square wave of ±[amp].
Uint8List _pcm(int amp, int ms) {
  final n = PronunciationService.sampleRate * ms ~/ 1000;
  final b = ByteData(n * 2);
  for (var i = 0; i < n; i++) {
    b.setInt16(i * 2, i.isEven ? amp : -amp, Endian.little);
  }
  return b.buffer.asUint8List();
}

const _loud = 8000; // about -12 dBFS
const _quiet = 30; // about -61 dBFS
const _noise =
    580; // about -35 dBFS: steady room noise, above the old -40 speech level (#423)
const _voice =
    1030; // about -30 dBFS: an ordinary voice, below the speech ceiling (#423)
const _soft =
    2600; // about -22 dBFS: a voice 13 dB above [_noise], below the speech ceiling
const _dip =
    1300; // about -28 dBFS: a softer syllable of [_soft], 7 dB above [_noise]
const _nearCeiling =
    2067; // about -24 dBFS: steady noise less than the gap below the speech ceiling
const _overCeiling =
    4125; // about -18 dBFS: steady noise above the speech ceiling
const _faded =
    58; // about -55 dBFS: [_noise] after a platform suppressor fades it (operator ruling, #433)
// about -70 dBFS: a microphone ramp-up dip in the first signal chunk (operator ruling, #433)
const _rampDip = 10;

/// The level of [_pcm] at [amp] in dB full scale, by the square-wave rule: the RMS of a
/// square wave is its amplitude. It does not go through [PronunciationService.dbfs].
double _dbfsOf(int amp) => 20 * math.log(amp / 32768) / math.ln10;

class _FakeTimer implements Timer {
  _FakeTimer(this.due, this.callback);
  final DateTime due;
  final void Function() callback;
  bool _active = true;
  @override
  bool get isActive => _active;
  @override
  int get tick => 0;
  @override
  void cancel() => _active = false;
}

class _FakeClock implements PronClock {
  DateTime _now = DateTime(2026, 10, 27, 9);
  final List<_FakeTimer> _timers = [];

  @override
  DateTime now() => _now;

  @override
  Timer timer(Duration after, void Function() callback) {
    final t = _FakeTimer(_now.add(after), callback);
    _timers.add(t);
    return t;
  }

  void advance(Duration d) {
    _now = _now.add(d);
    for (final t in List.of(_timers)) {
      if (t.isActive && !t.due.isAfter(_now)) {
        t.cancel();
        t.callback();
      }
    }
  }
}

/// Which recorder seam call throws, for the never-throws contract tests. The real recorder
/// swallows its own errors; the seam contract must not depend on that.
enum _Throws { start, cancel, stop, dispose }

class _FakeRecorder implements PronRecorder {
  _FakeRecorder({this.available = true, this.startGate, this.throws});
  final bool available;

  /// When set, [start] waits on it, like a pending microphone permission prompt.
  final Completer<void>? startGate;

  /// When set, that call throws a [StateError] after it counts itself.
  final _Throws? throws;
  StreamController<Uint8List>? ctl;
  int? startedAt;
  int stops = 0;
  int disposes = 0;

  void _maybeThrow(_Throws at) {
    if (throws == at) throw StateError('recorder $at failed');
  }

  @override
  Future<Stream<Uint8List>?> start(int sampleRate) async {
    if (!available) return null;
    if (startGate != null) await startGate!.future;
    _maybeThrow(_Throws.start);
    startedAt = sampleRate;
    // An async onCancel keeps the subscription's cancel future in the caller's zone. With
    // no onCancel, cancel() returns a root-zone future that fakeAsync cannot flush.
    ctl = StreamController<Uint8List>(onCancel: () async {
      _maybeThrow(_Throws.cancel);
    });
    return ctl!.stream;
  }

  @override
  Future<void> stop() async {
    stops++;
    _maybeThrow(_Throws.stop);
    final c = ctl;
    if (c == null) return;
    // close() completes only once a listener has seen the done event, so a stream nobody
    // listened to (a cancel during a pending start) is closed without waiting.
    final closed = c.close();
    if (c.hasListener) await closed;
  }

  @override
  Future<void> dispose() async {
    disposes++;
    _maybeThrow(_Throws.dispose);
  }
}

Future<void> _flush() => pumpEventQueue();

/// A speaker the test reads back: what it played, and how often it was stopped.
class _FakePlayer implements RecordingPlayer {
  _FakePlayer({this.playError});
  final Object? playError;
  final List<Uint8List> played = [];
  int stops = 0;
  int disposes = 0;

  @override
  Future<void> play(Uint8List wav) async {
    if (playError != null) throw playError!;
    played.add(wav);
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async => disposes++;
}

/// Firebase auth as `ensureCaller` sees it.
class _FakeCallerAuth implements CallerAuth {
  _FakeCallerAuth({this.hasUser = false, this.error});

  @override
  bool hasUser;
  final Object? error;
  int signIns = 0;

  @override
  Future<void> signInAnonymously() async {
    signIns++;
    if (error != null) throw error!;
    hasUser = true;
  }
}

class _Rig {
  _Rig({
    bool micAvailable = true,
    Completer<void>? startGate,
    _Throws? recorderThrows,
    this.reply,
    this.error,
    this.signInError,
    this.signInGate,
    Object? playError,
  })  : recorder = _FakeRecorder(
            available: micAvailable,
            startGate: startGate,
            throws: recorderThrows),
        player = _FakePlayer(playError: playError) {
    service = PronunciationService(
      recorder: recorder,
      clock: clock,
      player: player,
      signIn: () async {
        events.add('signIn');
        if (signInError != null) throw signInError!;
        if (signInGate != null) await signInGate!.future;
      },
      score: (payload) async {
        events.add('score');
        sent = payload;
        if (error != null) throw error!;
        return reply;
      },
    );
  }

  final _FakeRecorder recorder;
  final _FakePlayer player;
  final _FakeClock clock = _FakeClock();
  final Object? reply;
  final Object? error;
  final Object? signInError;

  /// When set, the sign-in waits on it: never completed, it is a black-holed network;
  /// completed late, it is a sign-in that lands after the check gave up.
  final Completer<void>? signInGate;
  final List<String> events = [];
  Map<String, Object?>? sent;
  late final PronunciationService service;

  /// Feeds [ms] of audio at [amp] in 100 ms chunks, advancing the clock with it.
  Future<void> feed(int amp, int ms) async {
    for (var t = 0; t < ms; t += 100) {
      if (recorder.ctl == null || recorder.ctl!.isClosed) return;
      clock.advance(const Duration(milliseconds: 100));
      if (recorder.ctl!.isClosed) return;
      recorder.ctl!.add(_pcm(amp, 100));
      await _flush();
    }
  }
}

/// A quiet stretch just past [PronunciationService.silenceAfterSpeech], so it ends a listen
/// that has heard speech, whatever the constant is (#180).
final int _endsListenMs =
    PronunciationService.silenceAfterSpeech.inMilliseconds + 300;

void main() {
  group('cutoffs (PIN-4, PIN-10)', () {
    test('are 75 and 60, as named constants', () {
      expect(PronunciationService.correctCutoff, 75);
      expect(PronunciationService.closeCutoff, 60);
    });

    test('75 or more is correct, 60 to 74 close, below 60 wrong', () {
      expect(PronunciationService.verdictFor(100), Judgement.correct);
      expect(PronunciationService.verdictFor(75), Judgement.correct);
      expect(PronunciationService.verdictFor(74.9), Judgement.close);
      expect(PronunciationService.verdictFor(60), Judgement.close);
      expect(PronunciationService.verdictFor(59.9), Judgement.wrong);
      expect(PronunciationService.verdictFor(0), Judgement.wrong);
    });
  });

  group('listen timing (#180)', () {
    test('a 2 s pause ends a listen, 20 s caps it, the call gives up at 30 s',
        () {
      expect(
          PronunciationService.silenceAfterSpeech, const Duration(seconds: 2));
      expect(PronunciationService.listenCap, const Duration(seconds: 20));
      expect(PronunciationService.callTimeout, const Duration(seconds: 30));
      expect(PronunciationService.callTimeout > PronunciationService.listenCap,
          isTrue,
          reason: 'the call outlasts the longest listen');
    });
  });

  group('reading a reply', () {
    test('the good fixture is correct with every score kept', () {
      final r = PronunciationResult.fromReply(_fixture(_goodFixture));
      expect(r.verdict, Judgement.correct);
      expect(r.overall, 98.6);
      expect(r.accuracy, 98);
      expect(r.fluency, 99);
      expect(r.completeness, 100);
      expect(r.words.map((w) => w.word), ['あたま', 'が', 'いたい', 'ん', 'です']);
      final atama = r.words.first;
      expect(atama.score, 97);
      expect(atama.errorType, 'None');
      expect(atama.syllableScores, [85, 100, 100]);
    });

    test('the mispronounced fixture is wrong (PronScore 44.8)', () {
      final r = PronunciationResult.fromReply(_fixture(_badFixture));
      expect(r.overall, 44.8);
      expect(r.verdict, Judgement.wrong);
      expect(r.words.first.errorType, 'Insertion');
      expect(r.words.first.isInserted, isTrue);
      expect(r.words[1].errorType, 'Mispronunciation');
      expect(r.words[1].syllableScores, [12, 64, 0]);
      expect(r.words[4].syllableScores, [6]);
    });

    test('the function shape (camelCase, flat syllable scores) reads too', () {
      final r = PronunciationResult.fromReply(<Object?, Object?>{
        'pronScore': 72.5,
        'accuracyScore': 70,
        'fluencyScore': 75,
        'completenessScore': 100,
        'words': [
          {
            'word': 'です',
            'accuracyScore': 70,
            'errorType': 'None',
            'syllables': [
              {'accuracyScore': 60},
              {'accuracyScore': 80},
            ],
          },
          {
            'word': 'が',
            'score': 90,
            'errorType': 'None',
            'syllableScores': [90],
          },
        ],
      });
      expect(r.verdict, Judgement.close);
      expect(r.overall, 72.5);
      expect(r.accuracy, 70);
      expect(r.fluency, 75);
      expect(r.completeness, 100);
      expect(r.words[0].syllableScores, [60, 80]);
      expect(r.words[1].score, 90);
      expect(r.words[1].syllableScores, [90]);
    });

    test('a reply with no PronScore is refused, not guessed', () {
      expect(() => PronunciationResult.fromReply({'words': []}),
          throwsFormatException);
      expect(
          () => PronunciationResult.fromReply(
              {'RecognitionStatus': 'NoMatch', 'NBest': []}),
          throwsFormatException);
      expect(() => PronunciationResult.fromReply(null), throwsFormatException);
    });
  });

  group('mora splitter (PIN-8)', () {
    test('plain kana are one mora each', () {
      expect(PronunciationService.splitMorae('あたま'), ['あ', 'た', 'ま']);
    });

    test('a small kana joins the letter before it', () {
      expect(PronunciationService.splitMorae('きょう'), ['きょ', 'う']);
      expect(PronunciationService.splitMorae('しゃしん'), ['しゃ', 'し', 'ん']);
      expect(PronunciationService.splitMorae('ファイル'), ['ファ', 'イ', 'ル']);
      expect(PronunciationService.splitMorae('くゎ'), ['くゎ']);
    });

    test('っ, ん and ー each count as one mora', () {
      expect(PronunciationService.splitMorae('がっこう'), ['が', 'っ', 'こ', 'う']);
      expect(PronunciationService.splitMorae('ラーメン'), ['ラ', 'ー', 'メ', 'ン']);
      expect(PronunciationService.splitMorae('ちょっと'), ['ちょ', 'っ', 'と']);
      expect(PronunciationService.splitMorae('コーヒー'), ['コ', 'ー', 'ヒ', 'ー']);
    });

    test('spaces and punctuation are not morae', () {
      expect(PronunciationService.splitMorae('です。'), ['で', 'す']);
      expect(PronunciationService.splitMorae(''), isEmpty);
    });
  });

  group('syllable-to-letter mapping (PIN-8)', () {
    test('both fixtures map every syllable to its mora by index', () {
      final good = PronunciationResult.fromReply(_fixture(_goodFixture));
      final atama = good.words.first.letters;
      expect(atama.map((l) => l.text), ['あ', 'た', 'ま']);
      expect(atama.map((l) => l.score), [85, 100, 100]);
      expect(atama.every((l) => l.fromSyllable), isTrue);
      expect(good.words.last.letters.map((l) => l.score), [93, 79]);

      final bad = PronunciationResult.fromReply(_fixture(_badFixture));
      final itai = bad.words[3].letters;
      expect(itai.map((l) => l.text), ['い', 'た', 'い']);
      expect(itai.map((l) => l.score), [7, 79, 42]);
      expect(bad.words[4].letters.single.score, 6);
    });

    test('a word with っ, ー or a small kana maps when the counts agree', () {
      const w = WordScore(
          word: 'ちょっと',
          score: 70,
          errorType: 'None',
          syllableScores: [90, 40, 85]);
      expect(w.letters.map((l) => l.text), ['ちょ', 'っ', 'と']);
      expect(w.letters.map((l) => l.score), [90, 40, 85]);
      expect(w.letters.every((l) => l.fromSyllable), isTrue);

      const r = WordScore(
          word: 'ラーメン',
          score: 88,
          errorType: 'None',
          syllableScores: [90, 50, 95, 100]);
      expect(r.letters.map((l) => l.score), [90, 50, 95, 100]);
    });

    test('when the counts differ the whole word takes its word score', () {
      const w = WordScore(
          word: 'がっこう',
          score: 66,
          errorType: 'Mispronunciation',
          syllableScores: [90, 40, 85]);
      expect(w.letters.map((l) => l.text), ['が', 'っ', 'こ', 'う']);
      expect(w.letters.map((l) => l.score), [66, 66, 66, 66]);
      expect(w.letters.any((l) => l.fromSyllable), isFalse);

      const omitted = WordScore(
          word: 'きょう', score: 0, errorType: 'Omission', syllableScores: []);
      expect(omitted.letters.map((l) => l.score), [0, 0]);
    });

    test(
        'the sentence letters line up, skipping punctuation and inserted words',
        () {
      final good = PronunciationResult.fromReply(_fixture(_goodFixture))
          .sentenceLetters(_sentence);
      expect(good.map((l) => l.text).join(), _sentence);
      expect(good.where((l) => l.score == null).map((l) => l.text), [' ', '。']);
      expect(good.first.score, 85);

      final bad = PronunciationResult.fromReply(_fixture(_badFixture))
          .sentenceLetters(_sentence);
      expect(bad.map((l) => l.text).join(), _sentence);
      // The inserted extra あたま is not in the sentence, so the sentence's あたま takes the
      // second, scored one.
      expect(bad.take(3).map((l) => l.score), [12, 64, 0]);
      expect(bad.firstWhere((l) => l.text == 'ん').score, 6);
    });
  });

  group('check(): scoring', () {
    test('records 16 kHz mono WAV and sends it with the hiragana reference',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      expect(rig.recorder.startedAt, 16000);
      await rig.feed(_loud, 1000);
      await rig.feed(_quiet, _endsListenMs);
      final r = await f;

      expect(r.verdict, Judgement.correct);
      expect(r.overall, 98.6);
      expect(rig.events, ['signIn', 'score']);
      expect(rig.sent!['referenceText'], _sentence);
      final wav = base64Decode(rig.sent!['audio']! as String);
      final h = ByteData.sublistView(wav);
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 12)), 'WAVE');
      expect(h.getUint16(20, Endian.little), 1, reason: 'PCM');
      expect(h.getUint16(22, Endian.little), 1, reason: 'mono');
      expect(h.getUint32(24, Endian.little), 16000, reason: 'sample rate');
      expect(h.getUint16(34, Endian.little), 16, reason: 'bits per sample');
      expect(h.getUint32(40, Endian.little), wav.length - 44);
      expect(wav.length - 44, greaterThan(0));
    });

    test('the mispronounced fixture comes back wrong', () async {
      final rig = _Rig(reply: _fixture(_badFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.wrong);
    });

    test('a network error is unverified, never wrong (PIN-3)', () async {
      final rig = _Rig(error: const SocketException('offline'));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      final r = await f;
      expect(r.verdict, Judgement.unverified);
      expect(r.overall, isNull);
    });

    test('a function error is unverified (PIN-3)', () async {
      final rig = _Rig(
          error: FirebaseFunctionsException(
              code: 'internal', message: 'azure 500'));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
    });

    test('a timed-out call is unverified (PIN-3)', () async {
      final rig = _Rig(error: TimeoutException('slow'));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
    });

    /// Runs a check under [fakeAsync] whose sign-in waits on [gate], feeds 800 ms of speech
    /// and the silence that ends the listen, and returns the pending result slot.
    PronunciationResult? Function() gatedCheck(FakeAsync async, _Rig rig) {
      PronunciationResult? result;
      rig.service.check(_sentence).then((r) => result = r);
      async.flushMicrotasks();
      for (var t = 0; t < 800; t += 100) {
        rig.clock.advance(const Duration(milliseconds: 100));
        rig.recorder.ctl!.add(_pcm(_loud, 100));
        async.flushMicrotasks();
      }
      for (var t = 0;
          t < _endsListenMs && !rig.recorder.ctl!.isClosed;
          t += 100) {
        rig.clock.advance(const Duration(milliseconds: 100));
        rig.recorder.ctl!.add(_pcm(_quiet, 100));
        async.flushMicrotasks();
      }
      expect(rig.events, ['signIn']);
      expect(result, isNull, reason: 'the sign-in is still pending');
      return () => result;
    }

    test('a sign-in that never returns is unverified at callTimeout (PIN-3)',
        () {
      fakeAsync((async) {
        final rig =
            _Rig(reply: _fixture(_goodFixture), signInGate: Completer<void>());
        final result = gatedCheck(async, rig);

        async.elapse(PronunciationService.callTimeout);
        async.flushMicrotasks();
        expect(result(), isNotNull,
            reason: 'callTimeout bounds the sign-in too');
        expect(result()!.verdict, Judgement.unverified);
        expect(rig.events, ['signIn'], reason: 'no call after the timeout');
      });
    });

    test('a sign-in that lands after callTimeout sends no audio', () {
      fakeAsync((async) {
        final gate = Completer<void>();
        final rig = _Rig(reply: _fixture(_goodFixture), signInGate: gate);
        final result = gatedCheck(async, rig);

        async.elapse(PronunciationService.callTimeout);
        async.flushMicrotasks();
        expect(result()!.verdict, Judgement.unverified);

        gate.complete();
        async.flushMicrotasks();
        async.elapse(PronunciationService.callTimeout);
        async.flushMicrotasks();
        expect(rig.events, ['signIn'],
            reason:
                'the check already returned, so the late sign-in spends no call');
        expect(rig.sent, isNull);
        expect(result()!.verdict, Judgement.unverified,
            reason: 'the result does not change');
      });
    });

    test('a sign-in that lands before callTimeout still sends the audio', () {
      fakeAsync((async) {
        final gate = Completer<void>();
        final rig = _Rig(reply: _fixture(_goodFixture), signInGate: gate);
        final result = gatedCheck(async, rig);

        async.elapse(
            PronunciationService.callTimeout - const Duration(seconds: 1));
        gate.complete();
        async.flushMicrotasks();
        expect(rig.events, ['signIn', 'score']);
        expect(result()!.verdict, Judgement.correct);
      });
    });

    test('a reply that cannot be read is unverified (PIN-3)', () async {
      final rig = _Rig(reply: {'error': 'nope'});
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
    });

    test('a failed sign-in is unverified and makes no call (PIN-3)', () async {
      final rig = _Rig(
          reply: _fixture(_goodFixture), signInError: StateError('no auth'));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, ['signIn']);
    });

    test('empty audio is unverified and makes no call (PIN-3)', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.recorder.ctl!.close();
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty);
    });

    test('no microphone is unverified and makes no call (PIN-3)', () async {
      final rig = _Rig(micAvailable: false, reply: _fixture(_goodFixture));
      expect(
          (await rig.service.check(_sentence)).verdict, Judgement.unverified);
      expect(rig.events, isEmpty);
    });
  });

  group('check(): a recorder seam that throws (PIN-3)', () {
    // The real recorder swallows its own errors. The seam contract is pinned here so a
    // replacement recorder that throws cannot hang the check or make it throw.
    Future<void> expectUnverifiedAndIdle(
        _Rig rig, Future<PronunciationResult> f) async {
      final r = await f.timeout(const Duration(seconds: 5),
          onTimeout: () => fail('check() hung on a throwing recorder'));
      expect(r.verdict, Judgement.unverified);
      expect(rig.service.listening.value, isFalse);
      expect(rig.service.level.value, 0);
      expect(rig.events, isEmpty,
          reason: 'nothing scorable, so no sign-in and no call');
    }

    test('start() throws: unverified, not thrown', () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.start);
      await expectUnverifiedAndIdle(rig, rig.service.check(_sentence));
      expect(rig.recorder.stops, 0);
    });

    test('stop() throws after speech: unverified, listening ends', () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.stop);
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      await expectUnverifiedAndIdle(rig, f);
      expect(rig.recorder.stops, 1);
    });

    test('the stream cancel throws after speech: unverified, listening ends',
        () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.cancel);
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      await expectUnverifiedAndIdle(rig, f);
      expect(rig.recorder.stops, 1,
          reason: 'a cancel that throws still releases the microphone');
    });

    test('stop() throws on a cancel during a pending start: unverified',
        () async {
      final gate = Completer<void>();
      final rig = _Rig(
          reply: _fixture(_goodFixture),
          startGate: gate,
          recorderThrows: _Throws.stop);
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.service.cancel();
      gate.complete();
      await expectUnverifiedAndIdle(rig, f);
      expect(rig.recorder.stops, 1);
    });

    test('dispose() throws: the service still releases its level stream',
        () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.dispose);
      await expectLater(rig.service.dispose(), completes);
      expect(rig.recorder.disposes, 1);
      expect(await rig.service.levels.isEmpty, isTrue,
          reason: 'the level stream is closed');
    });
  });

  group('check(): stopping by itself (PIN-5)', () {
    test('stops after a silence that follows speech', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      await rig.feed(_loud, 1000);
      await rig.feed(
          _quiet, PronunciationService.silenceAfterSpeech.inMilliseconds - 200);
      expect(done, isFalse, reason: 'a short pause does not end the listen');
      expect(rig.recorder.stops, 0);
      await rig.feed(_quiet, 400);
      await f;
      expect(done, isTrue);
      expect(rig.recorder.stops, 1);
      expect(rig.events, ['signIn', 'score']);
    });

    test('a pause inside the sentence does not end the listen', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      await rig.feed(_loud, 500);
      await rig.feed(_quiet, 600);
      await rig.feed(_loud, 500);
      expect(done, isFalse);
      await rig.feed(_quiet, _endsListenMs);
      await f;
      expect(done, isTrue);
    });

    test('never stops on silence before speech starts', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      await rig.feed(_quiet, 4000);
      expect(done, isFalse);
      expect(rig.recorder.stops, 0);
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.correct);
    });

    test('stops at the cap, even mid-speech', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final capMs = PronunciationService.listenCap.inMilliseconds;
      await rig.feed(_loud, capMs - 500);
      expect(done, isFalse);
      await rig.feed(_loud, 1000);
      final r = await f;
      expect(rig.recorder.stops, 1);
      expect(r.verdict, Judgement.correct,
          reason: 'speech at the cap is still scored');
      final wav = base64Decode(rig.sent!['audio']! as String);
      expect(
          wav.length - 44,
          lessThanOrEqualTo(
              capMs * PronunciationService.sampleRate ~/ 1000 * 2));
    });

    test('stops at the cap with no chunk arriving (a stalled stream)',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      rig.clock.advance(PronunciationService.listenCap);
      await _flush();
      final r = await f;
      expect(rig.recorder.stops, 1);
      expect(r.verdict, Judgement.unverified,
          reason: 'no speech, nothing to score');
      expect(rig.events, isEmpty);
    });

    test('silence all the way to the cap is unverified, with no call',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(
          _quiet, PronunciationService.listenCap.inMilliseconds + 500);
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty);
    });

    test('cancel() ends the listen as unverified, with no call', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 500);
      await rig.service.cancel();
      expect((await f).verdict, Judgement.unverified);
      expect(rig.recorder.stops, 1);
      expect(rig.events, isEmpty);
    });

    test('cancel() while the recorder start is pending still stops it',
        () async {
      final gate = Completer<void>();
      final rig = _Rig(reply: _fixture(_goodFixture), startGate: gate);
      final f = rig.service.check(_sentence);
      await _flush();
      expect(rig.recorder.startedAt, isNull,
          reason: 'the start is still pending');
      await rig.service.cancel();
      gate.complete();
      final r = await f;
      expect(r.verdict, Judgement.unverified);
      expect(rig.recorder.stops, 1,
          reason: 'the microphone it opened is closed');
      expect(rig.service.listening.value, isFalse);
      expect(rig.events, isEmpty);
    });

    test('dispose() releases the recorder', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      await rig.service.dispose();
      expect(rig.recorder.disposes, 1);
    });

    test('the timing constants are named and sane', () {
      expect(
          PronunciationService.silenceAfterSpeech, greaterThan(Duration.zero));
      expect(PronunciationService.listenCap,
          greaterThan(PronunciationService.silenceAfterSpeech));
      expect(PronunciationService.speechDbfs,
          greaterThan(PronunciationService.silenceDbfs));
    });
  });

  group('check(): live level (PIN-7)', () {
    test('streams a live level while recording and drops to 0 after', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final seen = <double>[];
      final sub = rig.service.levels.listen(seen.add);
      final listening = <bool>[];
      rig.service.listening
          .addListener(() => listening.add(rig.service.listening.value));

      final f = rig.service.check(_sentence);
      await _flush();
      expect(rig.service.listening.value, isTrue);
      await rig.feed(_quiet, 300);
      expect(rig.service.level.value, lessThan(0.1));
      await rig.feed(_loud, 300);
      expect(rig.service.level.value, greaterThan(0.5));
      await rig.feed(_quiet, _endsListenMs);
      await f;
      await _flush();

      expect(seen.where((v) => v > 0.5), isNotEmpty);
      expect(seen.where((v) => v < 0.1), isNotEmpty);
      expect(rig.service.level.value, 0);
      expect(rig.service.listening.value, isFalse);
      expect(listening, [true, false]);
      await sub.cancel();
    });
  });

  group('check(): a noisy room (#423)', () {
    test('speech over steady noise ends on the silence rule, not the cap',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(_noise, 1000);
      expect(done, isFalse, reason: 'room noise is not speech');
      await rig.feed(_loud, 1000);
      await rig.feed(_noise, _endsListenMs);
      await _flush();
      expect(done, isTrue,
          reason: 'noise after speech counts as silence and ends the listen');
      expect(rig.clock.now().difference(started),
          lessThan(PronunciationService.listenCap));
      expect(rig.recorder.stops, 1);
      expect((await f).verdict, Judgement.correct);
      expect(rig.events, ['signIn', 'score']);
    });

    test('a pause over noise inside the sentence does not end the listen',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      await rig.feed(_noise, 500);
      await rig.feed(_loud, 500);
      await rig.feed(_noise, 600);
      await rig.feed(_loud, 500);
      expect(done, isFalse);
      await rig.feed(_noise, _endsListenMs);
      await f;
      expect(done, isTrue);
    });

    test('noise alone runs to the cap and is unverified, never wrong',
        () async {
      final rig = _Rig(reply: _fixture(_badFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      await rig.feed(
          _noise, PronunciationService.listenCap.inMilliseconds - 500);
      expect(done, isFalse, reason: 'only the cap ends a noise-only listen');
      await rig.feed(_noise, 1000);
      final r = await f;
      expect(r.verdict, Judgement.unverified);
      expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
      expect(rig.service.lastRecording, isNull);
    });

    test('speech from the first chunk still counts in a quiet room', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 200);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.correct);
    });

    test('the test voices sit below the speech ceiling', () {
      // These levels make the cases below real: a voice at or above the ceiling is heard
      // whatever the room level is, so it could not show the defect.
      expect(_dbfsOf(_voice), closeTo(-30, 0.1));
      expect(_dbfsOf(_soft), closeTo(-22, 0.1));
      expect(_dbfsOf(_noise), closeTo(-35, 0.1));
      expect(_dbfsOf(_quiet), closeTo(-61, 0.5));
      for (final amp in [_voice, _soft]) {
        expect(
            _dbfsOf(amp), lessThan(PronunciationService.speechCeilingDbfs - 1));
        expect(_dbfsOf(amp), greaterThan(PronunciationService.speechDbfs));
      }
      expect(_dbfsOf(_soft) - _dbfsOf(_noise),
          greaterThan(PronunciationService.speechMarginDb));
      // The softer syllable is neither speech nor silence in the noisy room, and it would
      // be silence against a room level raised to the voice.
      expect(_dbfsOf(_dip), closeTo(-28, 0.1));
      expect(_dbfsOf(_dip) - _dbfsOf(_noise),
          greaterThan(PronunciationService.silenceMarginDb));
      expect(_dbfsOf(_dip) - _dbfsOf(_noise),
          lessThan(PronunciationService.speechMarginDb));
      expect(
          _dbfsOf(_dip),
          lessThan(PronunciationService.speechCeilingDbfs -
              PronunciationService.speechSilenceGapDb));
      expect(PronunciationService.roomPercentile, greaterThan(0));
      expect(PronunciationService.roomPercentile, lessThan(0.5));
    });

    test(
        'an ordinary voice from the first chunk is heard once the room falls '
        'quiet, and the silence span starts at its last sound', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(_voice, 600);
      final silence = PronunciationService.silenceAfterSpeech.inMilliseconds;
      await rig.feed(_quiet, silence - 100);
      await _flush();
      expect(done, isFalse,
          reason: 'the silence span starts at the last voice chunk');
      await rig.feed(_quiet, 100);
      await _flush();
      expect(done, isTrue, reason: 'the voice was heard, so silence ends it');
      expect(rig.clock.now().difference(started),
          Duration(milliseconds: 600 + silence));
      expect(rig.clock.now().difference(started),
          lessThan(PronunciationService.listenCap));
      expect((await f).verdict, Judgement.correct);
      expect(rig.events, ['signIn', 'score']);
      expect(rig.service.lastRecording, isNotNull);
    });

    test('a voice chunk heard late never moves the last-speech time back',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      // The loud chunks are heard at once. The ordinary ones before them are heard only
      // when the quiet stretch lowers the room level.
      await rig.feed(_voice, 300);
      await rig.feed(_loud, 200);
      final silence = PronunciationService.silenceAfterSpeech.inMilliseconds;
      await rig.feed(_quiet, silence - 100);
      await _flush();
      expect(done, isFalse,
          reason: 'the silence span starts at the last loud chunk');
      await rig.feed(_quiet, 100);
      await _flush();
      expect(done, isTrue);
      expect(rig.clock.now().difference(started),
          Duration(milliseconds: 500 + silence));
      expect((await f).verdict, Judgement.correct);
    });

    test('digital silence before steady noise does not make the room quiet',
        () async {
      final rig = _Rig(reply: _fixture(_badFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      // A microphone that sends no signal while it opens.
      await rig.feed(0, 200);
      await rig.feed(_noise, PronunciationService.listenCap.inMilliseconds);
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
    });

    test('digital silence through the room window does not lock the room quiet',
        () async {
      // Past the room window, so every measure inside it sees no signal at all.
      expect(PronunciationService.roomWindow.inMilliseconds, lessThan(600));
      final rig = _Rig(reply: _fixture(_badFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(0, 600);
      await rig.feed(_noise, PronunciationService.listenCap.inMilliseconds);
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
    });

    test(
        'a voice after a late-opening microphone and noise ends the listen '
        'on silence', () async {
      expect(PronunciationService.roomWindow.inMilliseconds, lessThan(600));
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(0, 600);
      await rig.feed(_noise, 500);
      await rig.feed(_loud, 800);
      await rig.feed(_noise, _endsListenMs);
      await _flush();
      expect(done, isTrue,
          reason: 'the room is the noise, so noise is silence');
      expect(rig.clock.now().difference(started),
          lessThan(PronunciationService.listenCap));
      expect((await f).verdict, Judgement.correct);
      expect(rig.events, ['signIn', 'score']);
    });

    test('one dropped chunk in a noisy room does not turn noise into speech',
        () async {
      final rig = _Rig(reply: _fixture(_badFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      await rig.feed(_noise, 1000);
      await rig.feed(_quiet, 100);
      await rig.feed(
          _noise, PronunciationService.listenCap.inMilliseconds - 1600);
      expect(done, isFalse, reason: 'only the cap ends a noise-only listen');
      await rig.feed(_noise, 1000);
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
    });

    test('a long voice over noise never raises the room level', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(_noise, 500);
      // Long enough that the voice is most of the listen so far, and that a room level
      // raised to the voice would leave the later voice chunks unheard for a full
      // silence span.
      await rig.feed(_soft, 6000);
      // A softer syllable. It is above the noisy room's silence level, so it is no silence.
      // Against a room level raised to the voice it would be silence and end the listen.
      await rig.feed(_dip, 100);
      await _flush();
      expect(done, isFalse, reason: 'the learner is still speaking');
      await rig.feed(_soft, 500);
      final silence = PronunciationService.silenceAfterSpeech.inMilliseconds;
      await rig.feed(_noise, silence - 100);
      await _flush();
      expect(done, isFalse,
          reason: 'every voice chunk is speech, the last one included');
      await rig.feed(_noise, 100);
      await _flush();
      expect(done, isTrue);
      expect(rig.clock.now().difference(started),
          Duration(milliseconds: 7100 + silence));
      expect((await f).verdict, Judgement.correct);
    });

    test(
        'steady noise that a suppressor fades after the start is not speech '
        '(#433)', () async {
      expect(_dbfsOf(_faded), closeTo(-55, 0.1));
      // The faded level makes the noise speech against it, so only the bound on judging
      // earlier chunks again keeps the noise unheard.
      expect(_dbfsOf(_noise),
          greaterThan(PronunciationService.speechLevelFor(_dbfsOf(_faded))));
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(_noise, 1000);
      await rig.feed(
          _faded, PronunciationService.listenCap.inMilliseconds - 1500);
      expect(done, isFalse, reason: 'no speech, so only the cap ends it');
      await rig.feed(_faded, 1000);
      final r = await f;
      expect(
          rig.clock.now().difference(started), PronunciationService.listenCap);
      expect(r.verdict, Judgement.unverified);
      expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
      expect(rig.service.lastRecording, isNull);
    });

    test('a quiet first chunk does not set the room (#433)', () async {
      expect(_dbfsOf(_rampDip), closeTo(-70, 0.5));
      // Against a room set by the dip, the noise would be speech.
      expect(_dbfsOf(_noise),
          greaterThan(PronunciationService.speechLevelFor(_dbfsOf(_rampDip))));
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_rampDip, 100);
      await rig.feed(
          _noise, PronunciationService.listenCap.inMilliseconds + 500);
      final r = await f;
      expect(r.verdict, Judgement.unverified);
      expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
      expect(rig.service.lastRecording, isNull);
    });

    // A late-opening microphone sends digital silence, then its ramp-up dip. The dip is
    // the first chunk that carries a signal, so it never sets the room either. The
    // digital silence ends inside the room window in one case and past it in the other.
    for (final silentMs in [200, 600]) {
      test(
          'a quiet first signal chunk after ${silentMs}ms of digital silence '
          'does not set the room (#433)', () async {
        expect(
            _dbfsOf(_noise),
            greaterThan(
                PronunciationService.speechLevelFor(_dbfsOf(_rampDip))));
        final rig = _Rig(reply: _fixture(_goodFixture));
        final f = rig.service.check(_sentence);
        await _flush();
        await rig.feed(0, silentMs);
        await rig.feed(_rampDip, 100);
        await rig.feed(
            _noise, PronunciationService.listenCap.inMilliseconds + 500);
        expect((await f).verdict, Judgement.unverified);
        expect(rig.events, isEmpty, reason: 'noise is not sent for scoring');
      });
    }

    test('a quiet first chunk before steady noise ends unverified on a Stop',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_rampDip, 100);
      await rig.feed(_noise, 2000);
      await rig.service.stopListening();
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty);
    });

    test('a quiet room keeps the fixed levels, a noisy one raises them', () {
      expect(PronunciationService.speechLevelFor(-61),
          PronunciationService.speechDbfs);
      expect(PronunciationService.silenceLevelFor(-61),
          PronunciationService.silenceDbfs);
      expect(PronunciationService.speechLevelFor(double.negativeInfinity),
          PronunciationService.speechDbfs);
      expect(PronunciationService.silenceLevelFor(double.negativeInfinity),
          PronunciationService.silenceDbfs);
      final noisy = PronunciationService.dbfs(_pcm(_noise, 100));
      expect(noisy, closeTo(-35, 0.5));
      expect(PronunciationService.speechLevelFor(noisy), greaterThan(noisy));
      expect(PronunciationService.silenceLevelFor(noisy), greaterThan(noisy),
          reason: 'the room level itself is silence');
      expect(PronunciationService.silenceLevelFor(noisy),
          lessThan(PronunciationService.speechLevelFor(noisy)));
      expect(PronunciationService.speechLevelFor(0),
          PronunciationService.speechCeilingDbfs,
          reason: 'a learner who speaks from the first chunk is still heard');
    });

    // The three tests below pin what the lesson
    // docs/learnings/azure-scoring-constants-need-a-real-device-run.md says about steady
    // noise. Their levels are amplitudes checked by [_dbfsOf], not by the level functions.
    test('steady noise well below the speech ceiling is silence after speech',
        () async {
      expect(
          _dbfsOf(_voice),
          lessThan(PronunciationService.speechCeilingDbfs -
              PronunciationService.speechSilenceGapDb -
              1));
      expect(_dbfsOf(_voice), greaterThan(PronunciationService.speechDbfs),
          reason: 'the old fixed rule counted this noise as speech');
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(_voice, 1000);
      await rig.feed(_loud, 1000);
      await rig.feed(_voice, _endsListenMs);
      await _flush();
      expect(done, isTrue);
      expect(rig.clock.now().difference(started),
          lessThan(PronunciationService.listenCap));
      expect((await f).verdict, Judgement.correct);
    });

    test(
        'steady noise just below the speech ceiling is not silence, so speech '
        'over it runs to the cap', () async {
      expect(_dbfsOf(_nearCeiling), closeTo(-24, 0.1));
      expect(_dbfsOf(_nearCeiling),
          lessThan(PronunciationService.speechCeilingDbfs));
      expect(
          _dbfsOf(_nearCeiling),
          greaterThan(PronunciationService.speechCeilingDbfs -
              PronunciationService.speechSilenceGapDb));
      final rig = _Rig(reply: _fixture(_goodFixture));
      var done = false;
      final f = rig.service.check(_sentence).whenComplete(() => done = true);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(_nearCeiling, 1000);
      await rig.feed(_loud, 1000);
      await rig.feed(
          _nearCeiling, PronunciationService.listenCap.inMilliseconds - 2500);
      await _flush();
      expect(done, isFalse, reason: 'this noise is neither speech nor silence');
      await rig.feed(_nearCeiling, 1000);
      await f;
      expect(
          rig.clock.now().difference(started), PronunciationService.listenCap);
    });

    test('steady noise above the speech ceiling counts as speech', () async {
      expect(_dbfsOf(_overCeiling), closeTo(-18, 0.1));
      expect(_dbfsOf(_overCeiling),
          greaterThan(PronunciationService.speechCeilingDbfs));
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      final started = rig.clock.now();
      await rig.feed(
          _overCeiling, PronunciationService.listenCap.inMilliseconds + 500);
      await f;
      expect(
          rig.clock.now().difference(started), PronunciationService.listenCap);
      expect(rig.events, ['signIn', 'score'],
          reason:
              'noise at or above the ceiling counts as speech, so it is sent for scoring');
    });

    test('the device-run lesson names each level with its constant', () {
      final lesson =
          lessonFile('azure-scoring-constants-need-a-real-device-run')
              .readAsStringSync();
      final body = lesson
          .substring(lesson.indexOf('---', 3) + 3)
          .replaceAll(RegExp(r'\s+'), ' ');
      final named = {
        for (final m in RegExp(r'`(\w+)` \((-?\d+)\)').allMatches(body))
          m.group(1)!: num.parse(m.group(2)!)
      };
      expect(named, {
        'speechDbfs': PronunciationService.speechDbfs,
        'silenceDbfs': PronunciationService.silenceDbfs,
        'speechSilenceGapDb': PronunciationService.speechSilenceGapDb,
        'speechCeilingDbfs': PronunciationService.speechCeilingDbfs,
      });
      expect(RegExp(r'\d\s*dB').hasMatch(body), isFalse,
          reason: 'a level in the lesson goes beside its constant name');
      expect(body, contains('`listenCap`'));
      expect(body, contains('exact zeros between words'));
      for (final flag in ['noiseSuppress', 'echoCancel']) {
        expect(body, contains('`$flag`'));
      }
    });

    test('the Speak-drill doc states the steady-noise rule of the listen', () {
      final doc = File('docs/japanese-lessons.md')
          .readAsStringSync()
          .replaceAll(RegExp(r'\s+'), ' ');
      final from = doc.indexOf('**Stops listening by itself.**');
      final to = doc.indexOf('**Stop scores, Cancel drops.**');
      expect(from, isNonNegative);
      expect(to, greaterThan(from));
      final rule = doc.substring(from, to);

      expect(rule,
          contains('its first chunk that carries a signal never sets the room'),
          reason: 'a microphone ramp-up dip cannot set the room (#433)');
      expect(
          rule,
          contains('Steady background noise at or above '
              '`PronunciationService.speechCeilingDbfs` counts as speech.'));
      expect(
          rule,
          contains(
              'Steady noise from `PronunciationService.speechLevelFor(room)` '
              'minus `PronunciationService.speechSilenceGapDb` up to the speech '
              'level is neither speech nor silence, so a listen that heard speech '
              'runs to `PronunciationService.listenCap` there, and Stop ends it.'));
      expect(rule, contains('Quieter steady noise is silence after speech.'));
      expect(
          rule,
          contains('A steady stretch at the room level that lasts '
              '`PronunciationService.roomWindow` confirms the room, so a later '
              'fall (a suppressor that fades the noise) never turns the earlier '
              'noise into speech.'));
      expect(doc, isNot(contains('is never speech')),
          reason: 'noise at or above the ceiling counts as speech, and the '
              'band below the speech level is neither speech nor silence');

      // Each member the rule names is declared in the service, and the rule gives
      // no level or time as a bare number.
      final source = File('lib/components/pages/quiet_room_practice/'
              'pronunciation_service.dart')
          .readAsStringSync();
      final members = {
        for (final m
            in RegExp(r'`PronunciationService\.(\w+)').allMatches(rule))
          m.group(1)!
      };
      expect(
          members,
          containsAll([
            'silenceAfterSpeech',
            'listenCap',
            'roomWindow',
            'speechCeilingDbfs',
            'speechLevelFor',
            'speechSilenceGapDb',
            'roomPercentile',
          ]));
      for (final member in members) {
        expect(
            RegExp('static [^;=(\\n]*\\b$member\\b\\s*[=(]').hasMatch(source),
            isTrue,
            reason: '$member is a static member of PronunciationService');
      }
      expect(RegExp(r'\d\s*(dB|ms\b|s\b)').hasMatch(rule), isFalse,
          reason: 'a level or a time in the rule goes by its constant name');
    });

    test('the recorder asks the platform for its voice filters', () {
      final c = RecordPackageRecorder.config(PronunciationService.sampleRate);
      expect(c.noiseSuppress, isTrue);
      expect(c.echoCancel, isTrue);
      expect(c.androidConfig.audioSource, AndroidAudioSource.voiceRecognition);
      expect(c.encoder, AudioEncoder.pcm16bits);
      expect(c.sampleRate, 16000);
      expect(c.numChannels, 1);
    });
  });

  group('stopListening(): the Stop button (#423)', () {
    test('ends the listen at once and scores what was heard', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_noise, 500);
      await rig.feed(_loud, 1000);
      await rig.feed(_noise, 300);
      await rig.service.stopListening();
      final r = await f;
      expect(r.verdict, Judgement.correct);
      expect(rig.recorder.stops, 1);
      expect(rig.service.listening.value, isFalse);
      expect(rig.events, ['signIn', 'score']);
      expect(rig.service.lastRecording, isNotNull);
    });

    test('a Stop before the room level is known still scores speech', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 200);
      await rig.service.stopListening();
      expect((await f).verdict, Judgement.correct);
    });

    test('a Stop after an ordinary voice from the first chunk still scores',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_voice, 600);
      await rig.feed(_quiet, 300);
      await rig.service.stopListening();
      expect((await f).verdict, Judgement.correct);
      expect(rig.events, ['signIn', 'score']);
      expect(rig.service.lastRecording, isNotNull);
    });

    test('a gap between words inside the room window sets the room level',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_voice, 200);
      await rig.feed(_quiet, 100);
      await rig.service.stopListening();
      expect((await f).verdict, Judgement.correct);
      expect(rig.events, ['signIn', 'score']);
    });

    test('a Stop that heard only noise is unverified, with no call', () async {
      final rig = _Rig(reply: _fixture(_badFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_noise, 2000);
      await rig.service.stopListening();
      expect((await f).verdict, Judgement.unverified);
      expect(rig.events, isEmpty);
    });

    test('does nothing when no listen is open', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      await rig.service.stopListening();
      expect(rig.recorder.stops, 0);
    });
  });

  group('the counting service (plan 2026-11-06, Task 5, PIN-2, D10)', () {
    late _FakeRecorder recorder;
    late _FakeClock clock;
    late List<String> calls;

    PronunciationService counting(_FakeCallerAuth auth,
        {bool micAvailable = true, Object? error, Object? reply}) {
      recorder = _FakeRecorder(available: micAvailable);
      clock = _FakeClock();
      calls = [];
      return PronunciationService.counting(
        auth: auth,
        recorder: recorder,
        clock: clock,
        score: (payload) async {
          calls.add(payload['referenceText'] as String);
          if (error != null) throw error;
          return reply;
        },
      );
    }

    /// 800 ms of speech, then the silence that ends the listen.
    Future<void> speak() async {
      await _flush();
      for (final (amp, ms) in [(_loud, 800), (_quiet, _endsListenMs)]) {
        for (var t = 0; t < ms; t += 100) {
          if (recorder.ctl == null || recorder.ctl!.isClosed) return;
          clock.advance(const Duration(milliseconds: 100));
          if (recorder.ctl!.isClosed) return;
          recorder.ctl!.add(_pcm(amp, 100));
          await _flush();
        }
      }
    }

    test('signs in through ensureCaller after the recording, then scores',
        () async {
      final auth = _FakeCallerAuth();
      final svc = counting(auth, reply: _fixture(_goodFixture));
      final f = svc.check(_sentence);
      await _flush();
      expect(auth.signIns, 0, reason: 'no caller is made before speech');
      await speak();
      final r = await f;
      expect(auth.signIns, 1);
      expect(calls, [_sentence], reason: 'scored against the hiragana');
      expect(r.verdict, Judgement.correct);
    });

    test('reuses an existing caller', () async {
      final auth = _FakeCallerAuth(hasUser: true);
      final svc = counting(auth, reply: _fixture(_goodFixture));
      final f = svc.check(_sentence);
      await speak();
      expect((await f).verdict, Judgement.correct);
      expect(auth.signIns, 0);
    });

    test('no microphone is unverified, with no sign-in and no call', () async {
      final auth = _FakeCallerAuth();
      final svc = counting(auth, micAvailable: false);
      final r = await svc.check(_sentence);
      expect(r.verdict, Judgement.unverified);
      expect(auth.signIns, 0);
      expect(calls, isEmpty);
    });

    test('a failed sign-in is unverified, never wrong', () async {
      final auth = _FakeCallerAuth(error: StateError('offline'));
      final svc = counting(auth, reply: _fixture(_goodFixture));
      final f = svc.check(_sentence);
      await speak();
      expect((await f).verdict, Judgement.unverified);
      expect(calls, isEmpty);
    });

    test('no connection to the function is unverified, never wrong', () async {
      final auth = _FakeCallerAuth(hasUser: true);
      final svc = counting(auth,
          error: FirebaseFunctionsException(
              code: 'unavailable', message: 'no network'));
      final f = svc.check(_sentence);
      await speak();
      expect((await f).verdict, Judgement.unverified);
      expect(calls, [_sentence]);
    });
  });

  // Every catch in the service reports through reportCaught (standards S4), and the
  // answer the caller sees does not change: still unverified, still no throw.
  group(
      'a say card that cannot be scored is unscored (plan 2026-11-30, Task 9)',
      () {
    // The say card grades Azure's verdict through gradeSpokenAnswer (probe_widgets.dart).
    Future<Grade> sayCardGrade(_Rig rig, {bool speak = true}) async {
      final f = rig.service.check(_sentence);
      await _flush();
      if (speak) await rig.feed(_loud, 800);
      await rig.feed(
          _quiet,
          speak
              ? _endsListenMs
              : PronunciationService.listenCap.inMilliseconds + 500);
      return gradeSpokenAnswer((await f).verdict).grade;
    }

    test('a failed Azure call', () async {
      expect(await sayCardGrade(_Rig(error: const SocketException('offline'))),
          Grade.unscored);
      expect(
          await sayCardGrade(_Rig(
              error: FirebaseFunctionsException(
                  code: 'internal', message: 'azure 500'))),
          Grade.unscored);
    });

    test('a failed sign-in', () async {
      expect(
          await sayCardGrade(_Rig(
              reply: _fixture(_goodFixture),
              signInError: StateError('no auth'))),
          Grade.unscored);
    });

    test('silence', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      expect(await sayCardGrade(rig, speak: false), Grade.unscored);
      expect(rig.events, isEmpty, reason: 'silence spends no call');
    });

    test('a scored answer still grades by the verdict', () async {
      expect(
          await sayCardGrade(_Rig(reply: _fixture(_goodFixture))), Grade.clear);
      expect(
          await sayCardGrade(_Rig(reply: _fixture(_badFixture))), Grade.wrong);
    });
  });

  group('playing the recording back (Learning rule 6)', () {
    Future<PronunciationResult> spoken(_Rig rig) async {
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      return f;
    }

    test('a scored sentence keeps the WAV it sent, and plays it', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      expect(rig.service.lastRecording, isNull);
      await spoken(rig);
      final sent = base64Decode(rig.sent!['audio']! as String);
      expect(rig.service.lastRecording, sent);
      expect(await rig.service.playRecording(), isTrue);
      expect(rig.player.played, [sent]);
    });

    test('a sentence Azure could not score can still be heard', () async {
      final rig = _Rig(error: const SocketException('offline'));
      expect((await spoken(rig)).verdict, Judgement.unverified);
      expect(rig.service.lastRecording, isNotNull);
      expect(await rig.service.playRecording(), isTrue);
      expect(rig.player.played, hasLength(1));
    });

    test('a failed sign-in keeps the recording too', () async {
      final rig = _Rig(
          reply: _fixture(_goodFixture), signInError: StateError('no auth'));
      await spoken(rig);
      expect(rig.service.lastRecording, isNotNull);
    });

    test('silence keeps nothing, and there is nothing to play', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(
          _quiet, PronunciationService.listenCap.inMilliseconds + 500);
      await f;
      expect(rig.service.lastRecording, isNull);
      expect(await rig.service.playRecording(), isFalse);
      expect(rig.player.played, isEmpty);
    });

    test('a new check drops the old recording and stops the playback first',
        () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      await spoken(rig);
      expect(rig.service.lastRecording, isNotNull);
      final stopsBefore = rig.player.stops;
      final f = rig.service.check(_sentence);
      await _flush();
      expect(rig.player.stops, stopsBefore + 1,
          reason: 'the microphone must not record the playback');
      expect(rig.service.lastRecording, isNull);
      await rig.service.cancel();
      await f;
      expect(rig.service.lastRecording, isNull,
          reason: 'a cancelled check keeps nothing');
    });

    test('forgetRecording() drops the recording, so nothing plays', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      await spoken(rig);
      expect(rig.service.lastRecording, isNotNull);
      rig.service.forgetRecording();
      expect(rig.service.lastRecording, isNull);
      expect(await rig.service.playRecording(), isFalse);
      expect(rig.player.played, isEmpty);
    });

    test('a player that fails says so and never throws', () async {
      final rig = _Rig(
          reply: _fixture(_goodFixture), playError: StateError('no speaker'));
      await spoken(rig);
      expect(await rig.service.playRecording(), isFalse);
    });

    test('dispose() releases the player', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      await spoken(rig);
      await rig.service.dispose();
      expect(rig.player.disposes, 1);
      expect(rig.service.lastRecording, isNull);
    });
  });

  group('caught errors reach reportCaught (S4)', () {
    late List<String> reasons;
    late List<bool> fatals;

    setUp(() {
      reasons = [];
      fatals = [];
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required reason, required fatal}) async {
        reasons.add(reason);
        fatals.add(fatal);
      };
    });

    tearDown(() {
      debugIsWebOverride = null;
      debugCrashRecorderOverride = null;
    });

    test('a function error is reported once, as non-fatal', () async {
      final rig = _Rig(
          error: FirebaseFunctionsException(
              code: 'internal', message: 'azure 500'));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
      expect(reasons, ['scoring a spoken sentence']);
      expect(fatals, [false]);
    });

    test('a scored sentence reports nothing', () async {
      final rig = _Rig(reply: _fixture(_goodFixture));
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.correct);
      expect(reasons, isEmpty);
    });

    test('a recorder stop that throws is reported', () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.stop);
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
      expect(reasons, ['stopping the pronunciation recorder']);
    });

    test('a stream cancel that throws is reported', () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.cancel);
      final f = rig.service.check(_sentence);
      await _flush();
      await rig.feed(_loud, 800);
      await rig.feed(_quiet, _endsListenMs);
      expect((await f).verdict, Judgement.unverified);
      expect(reasons, ['cancelling the pronunciation audio stream']);
    });

    test('a recorder dispose that throws is reported', () async {
      final rig =
          _Rig(reply: _fixture(_goodFixture), recorderThrows: _Throws.dispose);
      await expectLater(rig.service.dispose(), completes);
      expect(reasons, ['releasing the pronunciation recorder']);
    });
  });
}
