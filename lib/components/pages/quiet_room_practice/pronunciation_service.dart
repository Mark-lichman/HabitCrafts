// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Source plan: docs/plans/2026-10-27-azure-pronunciation-check.md.
//
// Checks a spoken sentence BY SOUND, not by spelling. The service records
// the learner, sends the audio and the sentence's hiragana to the `scorePronunciation` Cloud
// Function, and maps Azure's PronScore to a verdict. Spelling never enters the check, so a
// recognizer's choice of kanji cannot turn a correct sentence into a Close (PIN-1).
//
//   * Audio: 16 kHz mono 16-bit PCM, wrapped as WAV here (PIN-6). That is the format Azure's
//     short-audio endpoint takes.
//   * Listening stops by itself after a silence that follows speech, or at [listenCap]
//     (PIN-5). Silence before any speech never ends it. Speech and silence are judged
//     against the room (#423): each listen measures the room level from its first
//     [roomWindow] on, once a counted chunk exists, and its first chunk that carries a
//     signal never sets the room (operator ruling, #433).
//     Steady noise at or above [speechCeilingDbfs] counts as speech. Steady noise from
//     speechLevelFor(room) - [speechSilenceGapDb] up to the speech level is neither speech
//     nor silence, so a listen that heard speech runs to [listenCap] there, and Stop ends
//     it. Quieter steady noise is silence after speech. The room level is a low level of
//     the listen so far and only falls, so a learner who speaks at once is heard when the
//     first quiet stretch shows the real room. A steady stretch at the room level that
//     lasts [roomWindow] confirms the room, so a later fall (a suppressor fading the noise)
//     never turns the earlier noise into speech (operator ruling, #433).
//     The recorder also asks the platform for noise suppression and echo cancellation.
//   * [stopListening] is the Stop button (#423): it ends the listen at once and the check
//     scores what was heard.
//   * [level] and [levels] carry the live sound level for the drill's animation (PIN-7).
//   * PronScore decides (PIN-10): [correctCutoff] and up is correct, [closeCutoff] and up is
//     close, below is wrong (PIN-4).
//   * 🚨 Anything that cannot be scored is `unverified`, never `wrong` (PIN-3): no microphone,
//     a recorder that throws, no speech, a failed sign-in, a network or function error, or a
//     reply we cannot read. The speak drill (practice, not counted) sends unverified to
//     self-check; a counting spoken card writes it unscored, with no self-mark (plan
//     2026-11-06, Task 5, D10), or wrong after the revealing hint rung (plan 2026-11-06,
//     ASK-3).
//   * The learner can hear themselves (plan 2026-11-30, Task 9, Learning rule 6): a check that
//     heard speech keeps its WAV as [PronunciationService.lastRecording], scored or not, and
//     [PronunciationService.playRecording] plays it through the [RecordingPlayer] seam. A new
//     check stops the playback first, so the microphone never records it.
//
// The counting spoken cards of the Review session and Practice now score only through this
// service (plan 2026-11-06, Task 5, PIN-2). Their hosts build it with
// [PronunciationService.counting], whose sign-in seam is `ensureCaller` (anon_caller.dart).
//
// The recorder, the clock, the caller sign-in, the function call and the player are injectable
// seams, so tests need no microphone, no speaker, no network and no Firebase.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

import 'anon_caller.dart';
import 'speech_service.dart' show Judgement;

export 'speech_service.dart' show Judgement;

// --- seams -------------------------------------------------------------------

/// The microphone. [start] returns a stream of 16-bit little-endian mono PCM chunks at
/// [sampleRate], or null when no microphone can be opened.
abstract class PronRecorder {
  Future<Stream<Uint8List>?> start(int sampleRate);
  Future<void> stop();

  /// Releases the native recorder. The recorder cannot start again afterwards.
  Future<void> dispose();
}

/// Plays the learner's own recording back (plan 2026-11-30, Task 9, Learning rule 6).
abstract class RecordingPlayer {
  /// Plays [wav], a 16 kHz mono WAV ([PronunciationService.wav]). Completes when it ends.
  Future<void> play(Uint8List wav);
  Future<void> stop();

  /// Releases the native player. The player cannot play again afterwards.
  Future<void> dispose();
}

/// The real player, through just_audio. The WAV goes in as a `data:` URI, which the Android
/// player and the browser both read, so no file is written. The native player is made on the
/// first play, so a service that never plays touches no platform channel.
class JustAudioRecordingPlayer implements RecordingPlayer {
  AudioPlayer? _player;

  @override
  Future<void> play(Uint8List wav) async {
    final p = _player ??= AudioPlayer();
    await p.setAudioSource(
        AudioSource.uri(Uri.dataFromBytes(wav, mimeType: 'audio/wav')));
    await p.play();
  }

  @override
  Future<void> stop() async => _player?.stop();

  @override
  Future<void> dispose() async {
    final p = _player;
    _player = null;
    await p?.dispose();
  }
}

/// Time, so the silence and cap rules can be tested without waiting.
abstract class PronClock {
  DateTime now();
  Timer timer(Duration after, void Function() callback);
}

/// Makes sure a Firebase caller exists before the function call. The drill passes the
/// anonymous-caller helper (PIN-9); see [PronunciationService.new] for the default.
typedef CallerSignIn = Future<void> Function();

/// Calls `scorePronunciation` with `{audio, referenceText}` and returns the reply data.
typedef ScoreCall = Future<Object?> Function(Map<String, Object?> payload);

class SystemPronClock implements PronClock {
  const SystemPronClock();
  @override
  DateTime now() => DateTime.now();
  @override
  Timer timer(Duration after, void Function() callback) =>
      Timer(after, callback);
}

/// The real microphone, through the `record` package's PCM stream (Android and web).
class RecordPackageRecorder implements PronRecorder {
  AudioRecorder? _rec;

  /// The recorder settings (#423). The format stays 16-bit mono PCM at [sampleRate], the WAV
  /// Azure takes (PIN-6). The platform's noise suppression and echo cancellation are on, and
  /// Android records from its voice-recognition source, so the phone favors the near speaker
  /// over the room.
  static RecordConfig config(int sampleRate) => RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        noiseSuppress: true,
        echoCancel: true,
        androidConfig: const AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceRecognition),
      );

  @override
  Future<Stream<Uint8List>?> start(int sampleRate) async {
    try {
      final rec = _rec ??= AudioRecorder();
      // On Android this asks for RECORD_AUDIO. On web the browser raises its own prompt.
      if (!await rec.hasPermission()) return null;
      return await rec.startStream(config(sampleRate));
    } catch (e, st) {
      // No microphone reads as unverified, so the learner self-checks. The cause still
      // reaches Crashlytics, because a recorder that throws is a device fault.
      reportCaught(e, st, reason: 'opening the pronunciation recorder');
      return null;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _rec?.stop();
    } catch (e, st) {
      reportCaught(e, st, reason: 'stopping the pronunciation recorder');
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await _rec?.dispose();
    } catch (e, st) {
      reportCaught(e, st, reason: 'releasing the pronunciation recorder');
    }
    _rec = null;
  }
}

// --- results -----------------------------------------------------------------

/// One letter (one mora) of a word, with the score that colors it (PIN-8).
class LetterScore {
  const LetterScore(this.text, this.score, {required this.fromSyllable});

  /// The mora as written: one kana, or a kana with its small kana (きょ).
  final String text;
  final double score;

  /// True when the score is this mora's own syllable score; false for the whole-word fallback.
  final bool fromSyllable;
}

/// One letter of the sentence as the drill shows it. [score] is null for a space, punctuation
/// or a letter no scored word covers.
class SentenceLetter {
  const SentenceLetter(this.text, this.score);
  final String text;
  final double? score;
}

/// One word of Azure's reply.
class WordScore {
  const WordScore({
    required this.word,
    required this.score,
    required this.errorType,
    required this.syllableScores,
  });

  final String word;
  final double score;

  /// Azure's error type: None, Mispronunciation, Omission or Insertion.
  final String errorType;

  /// Azure's syllable scores in order. Azure returns empty syllable text for ja-JP, so these
  /// map to the word's morae by index only.
  final List<double> syllableScores;

  /// An extra word the learner said that is not in the sentence. The drill strikes it through.
  bool get isInserted => errorType == 'Insertion';

  /// Each mora with its syllable score, or every mora with the word score when Azure's
  /// syllable count differs from the mora count (the whole-word fallback).
  List<LetterScore> get letters {
    final morae = PronunciationService.splitMorae(word);
    if (morae.length == syllableScores.length) {
      return [
        for (var i = 0; i < morae.length; i++)
          LetterScore(morae[i], syllableScores[i], fromSyllable: true),
      ];
    }
    return [for (final m in morae) LetterScore(m, score, fromSyllable: false)];
  }
}

class PronunciationResult {
  const PronunciationResult({
    required this.verdict,
    this.overall,
    this.accuracy,
    this.fluency,
    this.completeness,
    this.words = const [],
  });

  /// Nothing could be scored. The speak drill sends this to self-check (PIN-3); a counting
  /// spoken card writes it unscored, with no self-mark (D10), or wrong after the revealing hint
  /// rung (plan 2026-11-06, ASK-3).
  const PronunciationResult.unverified() : this(verdict: Judgement.unverified);

  final Judgement verdict;

  /// Azure's PronScore, the score that decides [verdict] (PIN-10). Null when unverified.
  final double? overall;
  final double? accuracy;
  final double? fluency;
  final double? completeness;
  final List<WordScore> words;

  /// Reads the function's reply. Accepts both Azure's own shape (`NBest[0]`, PascalCase,
  /// scores either flat or under `PronunciationAssessment`) and a flattened camelCase shape,
  /// so the client does not break on how the function chooses to pass the reply through.
  ///
  /// 🚨 Throws [FormatException] when there is no PronScore. The caller turns that into
  /// unverified; a missing score is never read as 0, which would mark the learner wrong.
  factory PronunciationResult.fromReply(Object? data) {
    var m = _asMap(data);
    if (m == null) throw const FormatException('reply is not an object');
    final status = m['RecognitionStatus'] ?? m['recognitionStatus'];
    if (status != null && status != 'Success') {
      throw FormatException('recognition status $status');
    }
    final nbest = m['NBest'] ?? m['nBest'];
    if (nbest is List) {
      if (nbest.isEmpty) throw const FormatException('no NBest entry');
      m = _asMap(nbest.first);
      if (m == null) {
        throw const FormatException('NBest entry is not an object');
      }
    }
    final overall = _score(m, const ['PronScore', 'pronScore', 'overall']);
    if (overall == null) throw const FormatException('reply has no PronScore');

    final rawWords = m['Words'] ?? m['words'];
    final words = <WordScore>[];
    if (rawWords is List) {
      for (final rw in rawWords) {
        final w = _asMap(rw);
        if (w == null) continue;
        final text = w['Word'] ?? w['word'];
        if (text is! String) continue;
        words.add(WordScore(
          word: text,
          score: _score(w, const [
                'AccuracyScore',
                'accuracyScore',
                'accuracy',
                'score'
              ]) ??
              0,
          errorType: (_field(w, const ['ErrorType', 'errorType']) as String?) ??
              'None',
          syllableScores: _syllables(w),
        ));
      }
    }
    return PronunciationResult(
      verdict: PronunciationService.verdictFor(overall),
      overall: overall,
      accuracy: _score(m, const ['AccuracyScore', 'accuracyScore', 'accuracy']),
      fluency: _score(m, const ['FluencyScore', 'fluencyScore', 'fluency']),
      completeness: _score(
          m, const ['CompletenessScore', 'completenessScore', 'completeness']),
      words: words,
    );
  }

  /// The sentence letter by letter, each with the score of the mora that covers it (PIN-8).
  /// Inserted words are skipped, since they are not in the sentence. Spaces and punctuation
  /// get a null score.
  List<SentenceLetter> sentenceLetters(String sentence) {
    final scored = [
      for (final w in words)
        if (!w.isInserted) ...w.letters,
    ];
    final folded = _toHiragana(sentence);
    final out = <SentenceLetter>[];
    var pos = 0;
    var next = 0;
    while (pos < sentence.length) {
      if (next < scored.length) {
        final t = _toHiragana(scored[next].text);
        if (t.isNotEmpty && folded.startsWith(t, pos)) {
          final s = scored[next].score;
          for (var i = 0; i < t.length; i++) {
            out.add(SentenceLetter(sentence[pos + i], s));
          }
          pos += t.length;
          next++;
          continue;
        }
      }
      out.add(SentenceLetter(sentence[pos], null));
      pos++;
    }
    return out;
  }

  static Map<String, Object?>? _asMap(Object? v) =>
      v is Map ? v.map((k, val) => MapEntry('$k', val)) : null;

  /// A field read flat or from Azure's nested `PronunciationAssessment` object.
  static Object? _field(Map<String, Object?> m, List<String> keys) {
    final nested =
        _asMap(m['PronunciationAssessment'] ?? m['pronunciationAssessment']);
    for (final k in keys) {
      if (m[k] != null) return m[k];
      if (nested != null && nested[k] != null) return nested[k];
    }
    return null;
  }

  static double? _score(Map<String, Object?> m, List<String> keys) {
    final v = _field(m, keys);
    return v is num ? v.toDouble() : null;
  }

  static List<double> _syllables(Map<String, Object?> w) {
    final raw = w['Syllables'] ?? w['syllables'] ?? w['syllableScores'];
    if (raw is! List) return const [];
    final out = <double>[];
    for (final s in raw) {
      if (s is num) {
        out.add(s.toDouble());
        continue;
      }
      final sm = _asMap(s);
      final v = sm == null
          ? null
          : _score(sm,
              const ['AccuracyScore', 'accuracyScore', 'accuracy', 'score']);
      if (v != null) out.add(v);
    }
    return out;
  }
}

// --- the service -------------------------------------------------------------

class PronunciationService {
  PronunciationService({
    PronRecorder? recorder,
    PronClock? clock,
    CallerSignIn? signIn,
    ScoreCall? score,
    RecordingPlayer? player,
  })  : _recorder = recorder ?? RecordPackageRecorder(),
        _clock = clock ?? const SystemPronClock(),
        _signIn = signIn ?? _firebaseSignIn,
        _score = score ?? _callFunction,
        _player = player ?? JustAudioRecordingPlayer();

  /// The service a counting spoken card scores through (plan 2026-11-06, Task 5, PIN-2). Its
  /// sign-in seam is [ensureCaller] over [auth], so the hidden anonymous caller is made only
  /// after a recording, never for a learner who does not speak; a failed sign-in is
  /// unverified (PIN-9). The other seams are for tests.
  factory PronunciationService.counting({
    CallerAuth auth = const FirebaseCallerAuth(),
    PronRecorder? recorder,
    PronClock? clock,
    ScoreCall? score,
    RecordingPlayer? player,
  }) =>
      PronunciationService(
        recorder: recorder,
        clock: clock,
        signIn: () => ensureCaller(auth: auth),
        score: score,
        player: player,
      );

  final PronRecorder _recorder;
  final PronClock _clock;
  final CallerSignIn _signIn;
  final ScoreCall _score;
  final RecordingPlayer _player;

  Uint8List? _lastRecording;

  /// The WAV of the newest check that heard speech, kept whether or not Azure could score
  /// it, so the learner can hear themselves (Learning rule 6). Null before a check, during
  /// one, after a check that heard no speech or was cancelled, and after [forgetRecording].
  Uint8List? get lastRecording => _lastRecording;

  /// Drops [lastRecording], so a host that shows a new card never offers the old card's WAV.
  void forgetRecording() => _lastRecording = null;

  /// Plays [lastRecording] back. Returns false when there is none or the player fails; a
  /// failure is reported, never thrown.
  Future<bool> playRecording() async {
    final wav = _lastRecording;
    if (wav == null) return false;
    try {
      await _player.play(wav);
      return true;
    } catch (e, st) {
      reportCaught(e, st, reason: 'playing the learner’s recording back');
      return false;
    }
  }

  /// Stops a playback in progress, so the microphone never records it.
  Future<void> _stopPlayback() async {
    try {
      await _player.stop();
    } catch (e, st) {
      reportCaught(e, st, reason: 'stopping the recording playback');
    }
  }

  /// PronScore at or above this is correct (PIN-4). Tune from the drill's Recent scores.
  static const double correctCutoff = 75;

  /// PronScore at or above this, and below [correctCutoff], is close (PIN-4).
  static const double closeCutoff = 60;

  /// 16 kHz mono 16-bit PCM (PIN-6).
  static const int sampleRate = 16000;

  /// How long a quiet stretch after speech must last before listening stops (PIN-5). Three
  /// seconds, so a slow, long sentence with pauses is not cut off (#180).
  static const Duration silenceAfterSpeech = Duration(seconds: 3);

  /// The longest a listen runs, speech or not (PIN-5). Twenty seconds fits a slow, long
  /// grammar sentence (#180).
  static const Duration listenCap = Duration(seconds: 20);

  /// The lowest speech level (dB full scale). In a quiet room a chunk at or above it counts
  /// as speech. A noisy room raises the speech level above it ([speechLevelFor], #423).
  static const double speechDbfs = -40;

  /// The lowest silence level. In a quiet room a chunk below it counts as silence. A noisy
  /// room raises the silence level above it ([silenceLevelFor], #423). A chunk between the
  /// two levels does not refresh the last-speech time and does not end the listen by itself.
  /// The silence span is measured from the last speech chunk. A silence chunk ends the
  /// listen once that span reaches [silenceAfterSpeech].
  static const double silenceDbfs = -50;

  /// How long each listen hears the room before it judges any chunk (#423). After this span
  /// every new chunk measures the room again, once a counted chunk exists ([roomPercentile]).
  static const Duration roomWindow = Duration(milliseconds: 400);

  /// The room level is the level at this share of the listen's chunks so far, counted from
  /// the quietest (#423). A low share, so the gaps between a learner's words set the room
  /// level and their voice does not. From the sixth counted chunk on, it sits above the
  /// quietest chunk, so one dropped chunk in a noisy room does not make the room read as
  /// quiet. With five counted chunks or fewer it is the quietest chunk (operator ruling,
  /// #433). Only chunks that carry a signal count, and the listen's first chunk that
  /// carries a signal never counts (operator ruling, #433). The room level only falls during
  /// a listen: a later quiet stretch lowers it, and a long loud stretch never raises it.
  static const double roomPercentile = 0.2;

  /// A chunk counts as speech only this far above the room level (#423).
  static const double speechMarginDb = 12;

  /// A chunk counts as silence below this far above the room level, so steady room noise
  /// is silence (#423).
  static const double silenceMarginDb = 4;

  /// The speech level never rises above this, so a loud voice is heard at once even while
  /// the room level is still that voice (#423). A voice below it that fills the listen so
  /// far is heard once a quiet stretch lowers the room level ([roomPercentile]), unless a
  /// steady stretch of [roomWindow] already confirmed that level as the room
  /// (_Listen._confirmRoom).
  static const double speechCeilingDbfs = -20;

  /// The silence level stays at least this far below the speech level (#423).
  static const double speechSilenceGapDb = 6;

  /// The speech level for a room measured at [roomDbfs]: [speechMarginDb] above the room,
  /// never below [speechDbfs] and never above [speechCeilingDbfs] (#423).
  static double speechLevelFor(double roomDbfs) =>
      (roomDbfs + speechMarginDb).clamp(speechDbfs, speechCeilingDbfs);

  /// The silence level for a room measured at [roomDbfs]: [silenceMarginDb] above the room,
  /// never below [silenceDbfs], and [speechSilenceGapDb] or more below the speech level
  /// (#423).
  static double silenceLevelFor(double roomDbfs) => math.min(
      math.max(silenceDbfs, roomDbfs + silenceMarginDb),
      speechLevelFor(roomDbfs) - speechSilenceGapDb);

  /// The level shown as 0 by [level]; 0 dBFS shows as 1.
  static const double levelFloorDbfs = -60;

  /// How long the sign-in and the function call together may take before the check gives up
  /// as unverified. It stays above [listenCap] (#180).
  static const Duration callTimeout = Duration(seconds: 30);

  static const String functionName = 'scorePronunciation';
  static const String functionRegion = 'us-central1';

  static Judgement verdictFor(double pronScore) {
    if (pronScore >= correctCutoff) return Judgement.correct;
    if (pronScore >= closeCutoff) return Judgement.close;
    return Judgement.wrong;
  }

  final ValueNotifier<double> _level = ValueNotifier<double>(0);
  final ValueNotifier<bool> _listening = ValueNotifier<bool>(false);
  final StreamController<double> _levels = StreamController<double>.broadcast();

  /// Live microphone level, 0..1, while listening; 0 otherwise (PIN-7).
  ValueListenable<double> get level => _level;

  /// The same live level as a stream (PIN-7).
  Stream<double> get levels => _levels.stream;

  /// True while the microphone is open.
  ValueListenable<bool> get listening => _listening;

  _Listen? _active;

  /// Counts recorder starts. [cancel] records the latest start it covers in
  /// [_cancelledStart], so a cancel that lands while the start is still pending is not lost.
  int _starts = 0;
  int _cancelledStart = 0;

  /// Records the learner saying [hiragana] and scores it against [hiragana] (PIN-1).
  /// Never throws: anything that cannot be scored is [PronunciationResult.unverified],
  /// a recorder that throws from start or stop included.
  Future<PronunciationResult> check(String hiragana) async {
    // Set once this check has returned unverified. The sign-in and call closure reads it, so
    // a sign-in that resolves after callTimeout does not spend a function call on a result
    // nobody will read.
    var abandoned = false;
    _lastRecording = null;
    try {
      await _stopPlayback();
      final audio = await _record();
      if (audio == null) return const PronunciationResult.unverified();
      // Kept before the call, so a sentence Azure cannot score can still be heard.
      _lastRecording = audio;
      // One bound covers the sign-in and the call, so a black-holed network cannot hold the
      // check past callTimeout.
      final reply = await () async {
        await _signIn();
        if (abandoned) return null;
        return _score({
          'audio': base64Encode(audio),
          'referenceText': hiragana,
        });
      }()
          .timeout(callTimeout);
      return PronunciationResult.fromReply(reply);
    } catch (e, st) {
      // Recorder, network, function, sign-in, timeout and format errors all land here.
      // They are reported, and the answer is unverified because a sentence nobody could
      // score is never wrong (PIN-3).
      reportCaught(e, st, reason: 'scoring a spoken sentence');
      abandoned = true;
      return const PronunciationResult.unverified();
    }
  }

  /// Stops a listen in progress, or one whose recorder start is still pending. Its [check]
  /// returns unverified and makes no call.
  Future<void> cancel() async {
    _cancelledStart = _starts;
    final a = _active;
    if (a != null) await a.finish(cancelled: true);
  }

  /// The Stop button (#423): ends the listen in progress at once, and its [check] scores
  /// what was heard, by the same speech rule as a listen that stops by itself. A listen that
  /// heard no speech returns unverified and makes no call. Does nothing when no listen is
  /// open, a recorder start still pending included.
  Future<void> stopListening() async {
    final a = _active;
    if (a != null) await a.finish();
  }

  /// Returns the WAV, or null when there is nothing worth scoring (no microphone, no speech,
  /// empty audio, or a cancel).
  Future<Uint8List?> _record() async {
    await cancel();
    final start = ++_starts;
    final stream = await _recorder.start(sampleRate);
    if (stream == null) return null;
    if (_cancelledStart >= start) {
      // cancel() or dispose() ran while the start was pending (for example during the
      // first-run microphone prompt). Close the microphone it just opened.
      await _recorder.stop();
      return null;
    }
    final listen = _active = _Listen(this);
    _listening.value = true;
    listen.begin(stream);
    final pcm = await listen.done.future;
    if (identical(_active, listen)) _active = null;
    if (pcm == null || pcm.isEmpty) return null;
    return wav(pcm);
  }

  void _setLevel(double v) {
    _level.value = v;
    if (!_levels.isClosed) _levels.add(v);
  }

  /// Releases the level stream and the recorder. The service cannot listen again afterwards.
  /// Never throws: a recorder that fails to release still lets the level stream close.
  Future<void> dispose() async {
    await cancel();
    try {
      await _recorder.dispose();
    } catch (e, st) {
      // The recorder seam owns its native handle; the service has nothing more to free.
      reportCaught(e, st, reason: 'releasing the pronunciation recorder');
    }
    try {
      await _player.dispose();
    } catch (e, st) {
      reportCaught(e, st, reason: 'releasing the recording player');
    }
    _lastRecording = null;
    await _levels.close();
  }

  // --- audio helpers ---------------------------------------------------------

  /// RMS level of a 16-bit little-endian PCM chunk, in dB full scale.
  static double dbfs(Uint8List pcm) {
    final n = pcm.length ~/ 2;
    if (n == 0) return double.negativeInfinity;
    final b = ByteData.sublistView(pcm);
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      final s = b.getInt16(i * 2, Endian.little) / 32768.0;
      sum += s * s;
    }
    final rms = math.sqrt(sum / n);
    return rms == 0 ? double.negativeInfinity : 20 * math.log(rms) / math.ln10;
  }

  /// A 44-byte RIFF header around 16 kHz mono 16-bit PCM (PIN-6).
  static Uint8List wav(Uint8List pcm) {
    const channels = 1;
    const bits = 16;
    const byteRate = sampleRate * channels * bits ~/ 8;
    final h = ByteData(44);
    void tag(int at, String s) {
      for (var i = 0; i < 4; i++) {
        h.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    h.setUint32(4, 36 + pcm.length, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little); // PCM
    h.setUint16(22, channels, Endian.little);
    h.setUint32(24, sampleRate, Endian.little);
    h.setUint32(28, byteRate, Endian.little);
    h.setUint16(32, channels * bits ~/ 8, Endian.little);
    h.setUint16(34, bits, Endian.little);
    tag(36, 'data');
    h.setUint32(40, pcm.length, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(h.buffer.asUint8List())
          ..add(pcm))
        .toBytes();
  }

  // --- morae (PIN-8) -----------------------------------------------------------

  /// Small kana that join the letter before them, hiragana and katakana.
  static const String _small = 'ゃゅょぁぃぅぇぉゎャュョァィゥェォヮ';

  /// Splits kana into morae: a small kana joins the letter before it, and っ, ん and ー each
  /// count as one mora. Spaces and punctuation are dropped.
  static List<String> splitMorae(String kana) {
    final out = <String>[];
    for (final r in kana.runes) {
      final c = String.fromCharCode(r);
      if (!_isKana(r)) continue;
      if (_small.contains(c) && out.isNotEmpty) {
        out[out.length - 1] += c;
      } else {
        out.add(c);
      }
    }
    return out;
  }

  /// Hiragana, katakana and the long mark ー.
  static bool _isKana(int r) =>
      (r >= 0x3041 && r <= 0x3096) ||
      (r >= 0x30A1 && r <= 0x30FA) ||
      r == 0x30FC;

  // --- defaults ----------------------------------------------------------------

  /// Default caller: reuse any signed-in user, else sign in anonymously. The drill passes the
  /// shared anonymous-caller helper instead, which does the same (PIN-9).
  static Future<void> _firebaseSignIn() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) await auth.signInAnonymously();
  }

  static Future<Object?> _callFunction(Map<String, Object?> payload) async {
    final callable = FirebaseFunctions.instanceFor(region: functionRegion)
        .httpsCallable(functionName,
            options: HttpsCallableOptions(timeout: callTimeout));
    final r = await callable.call<Object?>(payload);
    return r.data;
  }
}

String _toHiragana(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    b.writeCharCode(r >= 0x30A1 && r <= 0x30F6 ? r - 0x60 : r);
  }
  return b.toString();
}

/// One recording session: collects PCM, drives the live level and decides when to stop.
///
/// The speech and silence levels adapt to the room (#423). No chunk is judged before
/// [PronunciationService.roomWindow] has passed, and the first chunk that carries a signal
/// never sets the room (operator ruling, #433). Steady noise at or above
/// [PronunciationService.speechCeilingDbfs] counts as speech. Steady noise from
/// speechLevelFor(room) - [PronunciationService.speechSilenceGapDb] up to the speech level
/// is neither speech nor silence, so a listen that heard speech runs to
/// [PronunciationService.listenCap] there, and Stop ends it. Quieter steady noise after
/// speech counts as silence. The room level can fall later in the listen. Each fall judges
/// the chunks not yet counted as speech again, so a voice that was first read as the room
/// is still heard, with its own times. A steady stretch at the room level that lasts
/// [PronunciationService.roomWindow] bounds that: no chunk before it is judged again
/// (operator ruling, #433, [_confirmRoom]).
class _Listen {
  _Listen(this.svc);

  final PronunciationService svc;
  final Completer<Uint8List?> done = Completer<Uint8List?>();
  final BytesBuilder _pcm = BytesBuilder(copy: true);
  StreamSubscription<Uint8List>? _sub;
  Timer? _cap;
  late final DateTime _started;
  DateTime? _lastSpeech;
  bool _heardSpeech = false;
  bool _finishing = false;

  /// The chunks not counted as speech so far, with their times and levels. A lower room
  /// level can still turn one into speech, until a steady stretch confirms the room
  /// ([_confirmRoom]). Digital silence is never speech, so it is left out.
  final List<(DateTime, double)> _unheard = [];

  /// The level of every chunk so far that carries a signal, but the first such chunk, in
  /// rising order. The first chunk that carries a signal can be a microphone ramp-up dip,
  /// even after digital silence from a late-opening microphone, so it never sets the room
  /// (operator ruling, #433). Digital silence (no signal at all) is not room noise, so it
  /// is left out too.
  final List<double> _sorted = [];

  /// Whether a chunk that carries a signal has arrived, so the next one is not the first.
  bool _sawSignal = false;

  /// When the current steady stretch at the room level started, or null outside one
  /// ([_confirmRoom]).
  DateTime? _steadySince;

  /// The room level and the silence level that follows from it. The room level is null
  /// until a chunk that carries a signal measures it. The silence level is set at every
  /// measure, and the first measure makes it non-null.
  double? _roomDbfs;
  double? _silenceAt;

  static final int _maxBytes = PronunciationService.sampleRate *
      2 *
      PronunciationService.listenCap.inMilliseconds ~/
      1000;

  void begin(Stream<Uint8List> stream) {
    _started = svc._clock.now();
    _cap = svc._clock.timer(PronunciationService.listenCap, () => finish());
    _sub = stream.listen(_onChunk,
        onDone: () => finish(), onError: (_) => finish());
  }

  void _onChunk(Uint8List chunk) {
    if (_finishing) return;
    final room = _maxBytes - _pcm.length;
    if (room > 0) {
      _pcm.add(
          chunk.length > room ? Uint8List.sublistView(chunk, 0, room) : chunk);
    }
    final db = PronunciationService.dbfs(chunk);
    const floor = PronunciationService.levelFloorDbfs;
    svc._setLevel(db.isFinite ? ((db - floor) / -floor).clamp(0.0, 1.0) : 0.0);

    final now = svc._clock.now();
    final first = db.isFinite && !_sawSignal;
    if (db.isFinite) {
      _sawSignal = true;
      _unheard.add((now, db));
    }
    // The first chunk that carries a signal is judged but never measures the room
    // (operator ruling, #433).
    if (db.isFinite && !first) {
      var lo = 0;
      var hi = _sorted.length;
      while (lo < hi) {
        final mid = (lo + hi) ~/ 2;
        if (_sorted[mid] < db) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      _sorted.insert(lo, db);
    }
    // No chunk is judged until one measures the room. The first chunk that carries a
    // signal can arrive past the room window, after digital silence, and the quiet-room
    // floor would read steady noise in it as speech.
    if (_sorted.isNotEmpty &&
        (_roomDbfs != null ||
            now.difference(_started) >= PronunciationService.roomWindow)) {
      _measureRoom();
      _confirmRoom(now, db);
      // A speech chunk has just set the last-speech time to now, so it never ends the listen.
      if (_heardSpeech &&
          db < _silenceAt! &&
          now.difference(_lastSpeech!) >=
              PronunciationService.silenceAfterSpeech) {
        finish();
        return;
      }
    }
    if (now.difference(_started) >= PronunciationService.listenCap ||
        room <= chunk.length) {
      finish();
    }
  }

  /// Measures the room from the chunks so far ([PronunciationService.roomPercentile]), sets
  /// the silence level, then judges every chunk not yet counted as speech and not yet
  /// confirmed as the room ([_confirmRoom]). The room level
  /// only falls. A chunk that a lower room level turns into speech keeps its own time, so
  /// the silence span still starts at the learner's last sound. With no chunk that measures
  /// the room, the levels sit at their quiet-room floor for this call only. Only [finish]
  /// measures then, so a Stop still judges what it has. The room level
  /// stays unset, so digital silence from a microphone that opens late never locks it
  /// at negative infinity.
  void _measureRoom() {
    final n = _sorted.length;
    final low = n == 0
        ? double.negativeInfinity
        : _sorted[((n - 1) * PronunciationService.roomPercentile).floor()];
    final room = n == 0 ? low : (_roomDbfs = math.min(_roomDbfs ?? low, low));
    final speechAt = PronunciationService.speechLevelFor(room);
    _silenceAt = PronunciationService.silenceLevelFor(room);
    _unheard.removeWhere((c) {
      final (at, db) = c;
      if (db < speechAt) return false;
      _heardSpeech = true;
      final last = _lastSpeech;
      if (last == null || at.isAfter(last)) _lastSpeech = at;
      return true;
    });
  }

  /// Bounds how far back a falling room judges again (operator ruling, #433). A chunk is
  /// steady when it is silence against the measured room and no more than
  /// [PronunciationService.silenceMarginDb] below the room level. Once a steady stretch has
  /// lasted [PronunciationService.roomWindow], the room it shows is confirmed: every chunk
  /// heard so far that is not speech stays unheard, whatever the room level does later. So
  /// steady noise that a platform suppressor fades after the start is never turned into
  /// speech. A voice from the first chunk is still heard if it leaves that band (a louder
  /// syllable or a gap) within [PronunciationService.roomWindow] of the first measure. A
  /// voice held in the band longer is taken as the room: a voice held within
  /// [PronunciationService.silenceMarginDb] of one level for two roomWindows with no gap
  /// reads as the room, the accepted trade-off of this bound (operator ruling, #433).
  void _confirmRoom(DateTime now, double db) {
    final room = _roomDbfs;
    final steady = room != null &&
        db.isFinite &&
        db < _silenceAt! &&
        db >= room - PronunciationService.silenceMarginDb;
    if (!steady) {
      _steadySince = null;
      return;
    }
    final since = _steadySince ??= now;
    if (now.difference(since) >= PronunciationService.roomWindow) {
      _unheard.clear();
    }
  }

  /// Ends the listen. Never throws and always completes [done], whatever the stream's cancel
  /// or the recorder's stop does, so [PronunciationService.check] cannot hang on a recorder
  /// seam that throws (the real one swallows its own errors; a seam need not).
  Future<void> finish({bool cancelled = false}) async {
    if (_finishing) {
      await done.future;
      return;
    }
    _finishing = true;
    _cap?.cancel();
    // A Stop or the end of the stream before a chunk measures the room judges what it has.
    // After that the newest chunk has already measured the room, so this changes nothing.
    _measureRoom();
    // Each call gets its own guard, so a cancel that throws still reaches stop() and the
    // microphone is released. A throw at either call leaves the microphone in an unknown
    // state, so its audio is not scored (PIN-3). The callers of finish are unawaited timer
    // and stream callbacks, so a rethrow would be an unhandled error, not a result.
    var failed = false;
    try {
      await _sub?.cancel();
    } catch (e, st) {
      reportCaught(e, st, reason: 'cancelling the pronunciation audio stream');
      failed = true;
    }
    var stopped = false;
    try {
      await svc._recorder.stop();
      stopped = !failed;
    } catch (e, st) {
      // stopped stays false.
      reportCaught(e, st, reason: 'stopping the pronunciation recorder');
    } finally {
      svc._setLevel(0);
      svc._listening.value = false;
      // No speech is nothing to score: sending silence would spend a call to learn nothing.
      done.complete(
          cancelled || !_heardSpeech || !stopped ? null : _pcm.takeBytes());
    }
  }
}
