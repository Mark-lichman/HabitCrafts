// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Speaking and listening for the Japanese drills. Wraps flutter_tts and speech_to_text so the
// drill screen holds none of the platform handling.
//
// 🚨 WHAT THIS CAN AND CANNOT DO. speech_to_text returns a TRANSCRIPT. A correct transcript means
// the learner produced something the recogniser could match to the right word -- it does NOT mean
// they pronounced it well. The recogniser will happily normalise a poor pronunciation into the
// correct word. So this supports SPOKEN RECALL, not pronunciation assessment, and the UI must not
// claim otherwise. Phoneme-level scoring needs a paid service (Azure Pronunciation Assessment,
// Speechace); see docs/japanese-lessons.md.
//
// That gap matters more in Japanese than most languages because VOWEL LENGTH IS PHONEMIC:
// おばさん / おばあさん and ここ / こうこう are different words, and the recogniser's language model
// will quietly pick the likelier one, hiding the error the learner most needs to see.
//
// 🚨 SECOND PROBLEM, handled in `judge()`: Android ASR returns kanji (貼ります) while the expected
// answer is hiragana (はります). There is no reading dictionary bundled, so the caller passes the
// answer's own kanji spellings as `kanjiForms`: EDICT2 spellings for a vocabulary word, and a
// sentence's speech-only kanji form (plan 2026-11-30, Task 9). The `_ruby` twin keeps to the
// N5/N4 kanji list, so 頭が痛いんです never matched あたまが いたいんです (#88). Extraction drafts
// the speech-only form with any kanji, its reading checked against the hiragana
// (pipeline/jp/publish.py), and the lesson file carries it (`GrammarExample.speechForms`).
// A vocabulary card carries such forms too (`JpWord.speech`): the word after its context
// phrase, 頭{あたま}が 痛{いた}いです, and the word alone. The practice screen passes them with
// the word's spellings (`wordKanjiForms`).
// A form may keep its `{reading}` brackets: judge() drops them, and it also takes each kanji
// word of such a form in its reading, so 頭がいたいです matches as 頭が痛いです does. A
// transcript that equals one of the forms is correct, and one that overlaps it is close.
// A kanji transcript that matches no kanji form still CANNOT be compared to the hiragana. Rather
// than call that wrong -- which would punish a correct answer -- `judge()` returns `unverified`
// and the UI shows what was heard so the learner decides. Being unable to check is not the same
// as being wrong, and conflating them teaches nothing.
//
// 🚨 A LISTEN ENDS AFTER A SILENCE THAT FOLLOWS SPEECH, NEVER BEFORE SPEECH (#88). The
// plugin's own pause rule started its clock when the microphone opened, so a learner who
// paused before speaking was cut off. [listenOnce] owns the rule instead: the recognizer's
// partial results are the speech signal, [SpeechService.silenceAfterSpeech] after the newest
// one the listen ends, and [SpeechService.listenCap] bounds it. A no-speech error before any
// speech opens the recognizer again.
//
// 🚨 ONE LISTEN AT A TIME, AND A STOP IS AN ANSWER. `cancel()` completes the pending
// `listenOnce` future at once with an empty, unverified result, so a Stop never leaves a listen
// in flight that lands later as a miss. Every listen takes an attempt token: a listen whose token
// is no longer current neither stops the recogniser nor closes the level tap, because both now
// belong to a newer attempt.
//
// 🚨 ON THE WEB, SAY-IT CARDS ASK FOR SPEECH ONLY WHERE THE BROWSER CAN RECORD (plan
// 2026-11-19, Task 9, PIN-6; operator ruling 2026-11-21). The say-it cards record the learner
// and Azure scores the audio (`PronunciationService`), so their gate is the recording path:
// [SpeechService.checkRecordingSupport] asks once per run ([browserRecordingSupport]) for
// `getUserMedia` and `MediaRecorder`. Where it is not [SpeechSupport.works], the say-it cards
// show the type-it form and credit no spoken attempt. A browser with recording and no
// recognizer (Firefox) keeps spoken say-it cards.
//
// The Web Speech probe is kept, and no screen reads it yet. The Practice screen calls
// [listenOnce] without consulting it, and a recognizer error in that listen still downgrades
// the probe's answer. speech_to_text runs on the web with `localeId: 'ja_JP'`, but a browser may have
// no recognizer at all or none for Japanese. [SpeechService.checkSpeechSupport] asks once per
// run ([browserSpeechSupport]) and caches the answer. A recognizer error that says the language
// is unsupported, or a recognizer that will not start, downgrades it later. Neither probe
// touches the other's answer. The phone always answers `works` to both: its paths are
// unchanged (PIN-9).

import 'dart:async';

import 'package:flutter/foundation.dart'
    show ValueNotifier, kIsWeb, visibleForTesting;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'mic_level.dart';
import 'speech_support_stub.dart'
    if (dart.library.js_interop) 'speech_support_web.dart' as support;

enum Judgement { correct, close, wrong, unverified }

/// What one probe found this browser offers for a spoken Japanese answer (plan 2026-11-19,
/// Task 9, PIN-6). The Web Speech probe and the recording probe both answer in this type.
enum SpeechSupport {
  /// The probe found no reason to refuse: for the Web Speech probe, a recognizer that takes
  /// Japanese or one the browser cannot rule out; for the recording probe, a way to record.
  /// The phone is always here.
  works,

  /// No speech recognizer at all (no `SpeechRecognition` on the page).
  noRecognizer,

  /// A recognizer, but the browser says it cannot take `ja-JP`.
  noJapanese,

  /// No way to record the learner (no `getUserMedia` or no `MediaRecorder`). Only the
  /// recording probe answers this.
  noRecorder,
}

/// Asks the browser what it offers for Japanese speech. Off the web it answers
/// [SpeechSupport.works] and touches nothing. [recognizerNames] are the page globals tried for
/// the recognizer; a test passes a name no browser has to reach [SpeechSupport.noRecognizer].
Future<SpeechSupport> browserSpeechSupport(
        {List<String> recognizerNames = const [
          'SpeechRecognition',
          'webkitSpeechRecognition',
        ]}) =>
    support.browserSpeechSupport(recognizerNames);

/// Asks the browser whether it can record the learner for a say-it card: `getUserMedia` on
/// the page global [navigatorName]'s `mediaDevices`, and one of [recorderNames] as a page
/// global. Off the web it answers [SpeechSupport.works] and touches nothing. A test passes
/// names no browser has to reach [SpeechSupport.noRecorder].
Future<SpeechSupport> browserRecordingSupport(
        {String navigatorName = 'navigator',
        List<String> recorderNames = const ['MediaRecorder']}) =>
    support.browserRecordingSupport(navigatorName, recorderNames);

/// The line a say-it card shows over its type-it form, or null where the probe answers
/// [SpeechSupport.works].
String? typeItLine(SpeechSupport? s) => switch (s) {
      SpeechSupport.noRecognizer =>
        'This browser has no speech recognition, so type it instead.',
      SpeechSupport.noJapanese =>
        'This browser cannot hear Japanese, so type it instead.',
      SpeechSupport.noRecorder =>
        'This browser cannot record your voice, so type it instead.',
      _ => null,
    };

class SpeechResult {
  const SpeechResult(this.heard, this.judgement);
  final String heard;
  final Judgement judgement;
}

/// The recogniser as [SpeechService] uses it. The default wraps speech_to_text; tests pass a
/// fake, so the listen, Stop and error paths run without a platform channel.
abstract class SttEngine {
  /// Starts the recogniser. [onError] receives the platform's raw error code.
  Future<bool> initialize({required void Function(String code) onError});

  /// Listens once, with no pause rule or time limit of its own: [SpeechService] decides
  /// when a pause or its cap ([listenFor]) ends the listen. The plugin engine does not pass
  /// [listenFor] on, because the plugin's own timer outlives a reopened listen.
  /// [onPartial] receives every hypothesis of each result so far, and [onFinal] every
  /// hypothesis of the final result.
  Future<void> listen({
    required Duration listenFor,
    required void Function(List<String> alternates) onPartial,
    required void Function(List<String> alternates) onFinal,
    required void Function(double raw) onLevel,
  });
  Future<void> stop();
  Future<void> cancel();
  bool get isListening;
}

/// The voice as [SpeechService] uses it. The default wraps flutter_tts.
abstract class TtsEngine {
  /// Rate, volume and pitch. Called once, before the first speak.
  Future<void> configure();

  /// Every installed voice, as flutter_tts reports them (name and locale).
  Future<List<Map<String, String>>> voices();
  Future<List<String>> languages();
  Future<void> use(Map<String, String> voice);
  Future<void> speak(String text);
  Future<void> stop();

  /// Called when an utterance finishes, is cancelled or fails.
  set onDone(void Function()? f);
}

/// The app's own speech_to_text engine on [plugin], so a test runs the plugin's real error
/// and cancel order over a fake platform.
@visibleForTesting
SttEngine pluginSttEngine(stt.SpeechToText plugin) => _PluginStt(plugin);

class _PluginStt implements SttEngine {
  _PluginStt([stt.SpeechToText? plugin]) : _stt = plugin ?? stt.SpeechToText();

  final stt.SpeechToText _stt;

  @override
  Future<bool> initialize({required void Function(String code) onError}) =>
      _stt.initialize(
        onError: (e) => onError(e.errorMsg),
        onStatus: (_) {},
        debugLogging: false,
      );

  @override
  Future<void> listen({
    required Duration listenFor,
    required void Function(List<String> alternates) onPartial,
    required void Function(List<String> alternates) onFinal,
    required void Function(double raw) onLevel,
  }) =>
      _stt.listen(
        onSoundLevelChange: onLevel,
        onResult: (r) {
          // Keep EVERY hypothesis, not just the top one. The recogniser often ranks a kanji
          // spelling first and a kana spelling second; the kana one is the surest hypothesis
          // to compare, but a kanji one that equals a kanji form also judges correct.
          final alternates =
              r.alternates.map((a) => a.recognizedWords).toList();
          r.finalResult ? onFinal(alternates) : onPartial(alternates);
        },
        // 🚨 No `pauseFor`. The plugin starts its pause clock when the listen opens, so a
        // learner who takes 3 s to begin was cut off before speaking (#88). The service
        // ends the listen on a silence after speech instead. Partial results are the speech
        // signal, and on the web they also keep the browser listening across a pause.
        // 🚨 `cancelOnError` stays false. With it true the plugin cancels AFTER the error
        // callback returns, and Android marks every error permanent. The service opens the
        // recogniser again inside that callback on a no-speech error before speech, so the
        // plugin's cancel closed the new listen and it sat dead until the cap (#88). The
        // service ends a listen itself on every other error: see [SpeechService.listenOnce].
        // 🚨 No `listenFor` either. The service cap and [SpeechService.listenOnce] own the
        // end of a listen. The plugin arms a Dart timer per listen and cancels only the
        // newest, so each reopen left a live timer that cut the NEXT listen short of the cap.
        // No platform reads the option: only that Dart timer does.
        listenOptions: stt.SpeechListenOptions(
          localeId: 'ja_JP',
          partialResults: true,
          cancelOnError: false,
        ),
      );

  @override
  Future<void> stop() => _stt.stop();

  @override
  Future<void> cancel() => _stt.cancel();

  @override
  bool get isListening => _stt.isListening;
}

class _PluginTts implements TtsEngine {
  final FlutterTts _tts = FlutterTts();
  void Function()? _onDone;

  @override
  set onDone(void Function()? f) => _onDone = f;

  @override
  Future<void> configure() async {
    _tts
      ..setCompletionHandler(() => _onDone?.call())
      ..setCancelHandler(() => _onDone?.call())
      ..setErrorHandler((_) => _onDone?.call());
    await _tts.setSpeechRate(kIsWeb ? 0.9 : 0.42); // the web rate scale differs
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    // Not on web: the web implementation does not resolve the completion handler
    // reliably there, so awaiting speak() can hang and the button looks dead.
    if (!kIsWeb) await _tts.awaitSpeakCompletion(true);
  }

  @override
  Future<List<Map<String, String>>> voices() async {
    final raw = await _tts.getVoices;
    return (raw is List ? raw : const [])
        .map((v) => Map<String, String>.from(
            (v as Map).map((k, val) => MapEntry('$k', '$val'))))
        .toList();
  }

  @override
  Future<List<String>> languages() async {
    final l = await _tts.getLanguages;
    return l is List ? l.map((e) => e.toString()).toList() : const [];
  }

  @override
  Future<void> use(Map<String, String> voice) async {
    await _tts.setVoice(voice);
    await _tts.setLanguage(voice['locale'] ?? 'ja-JP');
  }

  @override
  Future<void> speak(String text) => _tts.speak(text);

  @override
  Future<void> stop() => _tts.stop();
}

/// The runtime microphone permission. On web the browser owns the prompt (see
/// [SpeechService.prepareMic]).
Future<bool> _pluginMicPermission() async {
  if (kIsWeb) return true;
  final status = await Permission.microphone.request();
  return status.isGranted;
}

class SpeechService {
  SpeechService._()
      : _sttSeam = null,
        _ttsSeam = null,
        _micPermission = _pluginMicPermission,
        _web = kIsWeb,
        _browserSpeech = browserSpeechSupport,
        _browserRecording = browserRecordingSupport;
  static final SpeechService instance = SpeechService._();

  /// A service on fake engines, for tests. [web] makes it act as the web build, where
  /// [browserSpeech] answers what the browser offers for Web Speech and [browserRecording]
  /// whether it can record (null asks the real browser).
  @visibleForTesting
  SpeechService.withEngines({
    required SttEngine stt,
    required TtsEngine tts,
    Future<bool> Function()? micPermission,
    bool web = false,
    Future<SpeechSupport> Function()? browserSpeech,
    Future<SpeechSupport> Function()? browserRecording,
  })  : _sttSeam = stt,
        _ttsSeam = tts,
        _micPermission = micPermission ?? (() async => true),
        _web = web,
        _browserSpeech = browserSpeech ?? browserSpeechSupport,
        _browserRecording = browserRecording ?? browserRecordingSupport;

  final SttEngine? _sttSeam;
  final TtsEngine? _ttsSeam;
  final Future<bool> Function() _micPermission;
  final bool _web;
  final Future<SpeechSupport> Function() _browserSpeech;
  final Future<SpeechSupport> Function() _browserRecording;

  SpeechSupport? _support;
  Future<SpeechSupport>? _supportCheck;

  SpeechSupport? _recording;
  Future<SpeechSupport>? _recordingCheck;

  /// Whether the browser can record the learner for a say-it card, or null on the web until
  /// [checkRecordingSupport] has its answer. Off the web always [SpeechSupport.works]. The
  /// say-it cards gate on this, never on [speechSupport]: Azure scores their recording.
  SpeechSupport? get recordingSupport =>
      _web ? _recording : SpeechSupport.works;

  /// Asks the browser once whether it can record, and keeps the answer. A probe that throws
  /// cannot rule recording out, so it answers [SpeechSupport.works]: a recording that then
  /// fails is unscored, never wrong (PIN-3). Recognizer errors never change this answer.
  Future<SpeechSupport> checkRecordingSupport() {
    if (!_web) return Future.value(SpeechSupport.works);
    final known = _recording;
    if (known != null) return Future.value(known);
    return _recordingCheck ??= () async {
      SpeechSupport s;
      try {
        s = await _browserRecording();
      } catch (e, st) {
        reportCaught(e, st,
            reason: 'probing the browser for recording support');
        s = SpeechSupport.works;
      }
      return _recording ??= s;
    }();
  }

  /// What the browser offers for a spoken Japanese answer, or null on the web until
  /// [checkSpeechSupport] has its answer. Off the web always [SpeechSupport.works].
  SpeechSupport? get speechSupport => _web ? _support : SpeechSupport.works;

  /// Asks the browser once and keeps the answer; later calls return it. A probe that throws
  /// cannot rule speech out, so it answers [SpeechSupport.works]. The say-it cards never read
  /// this answer: they gate on [checkRecordingSupport].
  Future<SpeechSupport> checkSpeechSupport() {
    if (!_web) return Future.value(SpeechSupport.works);
    final known = _support;
    if (known != null) return Future.value(known);
    return _supportCheck ??= () async {
      SpeechSupport s;
      try {
        s = await _browserSpeech();
      } catch (e, st) {
        reportCaught(e, st,
            reason: 'probing the browser for Japanese speech support');
        s = SpeechSupport.works;
      }
      // A recognizer error may have downgraded it while the probe ran: that one stands.
      return _support ??= s;
    }();
  }

  /// Marks speech as unusable in this browser from what the recognizer itself reported.
  void _downgrade(SpeechSupport s) {
    if (_web) _support = s;
  }

  // Built on first use, so a test service never touches a platform channel.
  late final TtsEngine _tts = _ttsSeam ?? _PluginTts();
  late final SttEngine _stt = _sttSeam ?? _PluginStt();

  /// The longest [speak] waits for the voice to finish before it returns (PIN-15). A longer
  /// sentence keeps playing after this; the drill's Play guard releases at the cap.
  static const Duration speakWait = Duration(seconds: 3);

  /// The longest [speakAndWait] waits for the voice's completion handler. It is a safety cap
  /// for a platform that never calls the handler (the web), set above the longest lesson
  /// sentence at the app's speech rate.
  static const Duration speakAndWaitCap = Duration(seconds: 15);

  bool _ttsReady = false;
  bool _sttReady = false;

  /// Live microphone amplitude, 0..1, for the listening indicator.
  ///
  /// Two sources feed this, because no single one covers every platform:
  ///
  ///   * Android and iOS: `speech_to_text`'s `onSoundLevelChange`.
  ///   * Web: [MicLevelTap], our own Web Audio reading. 🚨 speech_to_text's web
  ///     implementation NEVER emits `onSoundLevelChange` -- the Web Speech API has no such
  ///     callback -- so without the tap this stays flat in Chrome.
  ///
  /// 🚨 WHERE NEITHER SOURCE WORKS THIS STAYS AT 0, and the UI must then show a still
  /// "Listening" state rather than a moving one. An indicator that animates while nothing is
  /// being measured claims to hear the person when it cannot.
  final ValueNotifier<double> level = ValueNotifier<double>(0);

  /// The recogniser's last complaint as a plain sentence (see [describeError]), or null. Read
  /// by the drill so a failure says something instead of looking like a slow answer.
  String? lastError;

  final MicLevelTap _levelTap = MicLevelTap();

  /// Platforms report sound level on different scales (dB-ish, ranges vary by device),
  /// so normalise against a decaying observed maximum rather than a hardcoded ceiling.
  double _levelMax = 1;

  void _onLevel(double raw) {
    final v = raw.abs();
    _levelMax = (_levelMax * 0.995).clamp(1.0, double.infinity);
    if (v > _levelMax) _levelMax = v;
    level.value = (v / _levelMax).clamp(0.0, 1.0);
  }

  /// True only once the recogniser has actually initialised. The drill uses this to decide
  /// whether to offer the microphone at all, rather than offering a button that fails.
  bool get canListen => _sttReady;
  bool get isListening => _stt.isListening;

  /// 🚨 BIND AN ACTUAL VOICE, not just a language.
  ///
  /// flutter_tts's web `_setLanguage` reads `synth.getVoices()` and only assigns
  /// `utterance.voice` if that list is ALREADY populated. At init it is not -- browsers
  /// fill it asynchronously -- so the utterance keeps the default English voice, Chrome
  /// is handed kana to read with Microsoft David, and the result is SILENCE with no
  /// error raised. The platform was never the problem; the voice was never bound.
  Map<String, String>? _jaVoice;

  Future<Map<String, String>?> _findJapaneseVoice() async {
    if (_jaVoice != null) return _jaVoice;
    for (var attempt = 0; attempt < 6; attempt++) {
      try {
        final list = await _tts.voices();
        if (list.isNotEmpty) {
          for (final v in list) {
            if ((v['locale'] ?? '').toLowerCase().startsWith('ja')) {
              return _jaVoice = v;
            }
          }
          return null; // loaded, and genuinely no Japanese voice
        }
      } catch (_) {
        // quiet: the web fills its voice list late, so a failed read is retried after a
        // short wait. If no voice ever loads, the caller shows the learner a message.
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return null;
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _tts.onDone = _speechDone;
    await _tts.configure();
    _ttsReady = true;
  }

  /// Binds the Japanese voice. Returns null when it is bound, or a message saying why not.
  Future<String?> _bindVoice() async {
    await _initTts();
    final v = await _findJapaneseVoice();
    if (v == null) {
      final langs = await voices();
      return langs.isEmpty
          ? 'No speech voices are available yet. Try again in a moment.'
          : 'No Japanese voice found. Available: ${langs.take(6).join(', ')}';
    }
    await _tts.use(v);
    return null;
  }

  /// Speaks Japanese text. Returns null on success, or a message explaining why not.
  Future<String?> speak(String text) async {
    try {
      final err = await _bindVoice();
      if (err != null) return err;
      // 🚨 Do NOT stop() first. `_stop()` calls synth.cancel(), whose state change
      // arrives on a later event, and `_speak` refuses to run unless the state is
      // already stopped -- so a stop immediately before a speak silently eats it.
      await _tts.speak(text).timeout(speakWait, onTimeout: () {});
      return null;
    } catch (e, st) {
      reportCaught(e, st, reason: 'speaking Japanese text');
      return _speechFailed(e);
    }
  }

  /// The platform's language list, for diagnostics. May be empty on a first web call.
  Future<List<String>> voices() async {
    try {
      return await _tts.languages();
    } catch (e, st) {
      reportCaught(e, st, reason: 'listing the speech languages');
      return const [];
    }
  }

  /// The utterance [speakAndWait] is waiting on, or null.
  Completer<void>? _speaking;

  void _speechDone() {
    final s = _speaking;
    _speaking = null;
    if (s != null && !s.isCompleted) s.complete();
  }

  /// Speaks Japanese text and completes when the voice says it has finished: the completion
  /// handler, a cancel or an error, or [stopSpeaking]. [speakAndWaitCap] bounds the wait for a
  /// platform that never calls the handler. Returns null on success, or a message saying why
  /// not. A caller that opens the microphone after this never records the app's own voice.
  Future<String?> speakAndWait(String text) async {
    try {
      final err = await _bindVoice();
      if (err != null) return err;
      _speechDone(); // a voice still awaited is over: this utterance replaces it
      final done = _speaking = Completer<void>();
      // Not awaited: off the web speak() itself waits for the voice, on the web it returns
      // at once. The handler is the one signal both share.
      unawaited(_tts.speak(text).then((_) {}, onError: (Object _) {
        if (identical(_speaking, done)) _speechDone();
      }));
      await done.future.timeout(speakAndWaitCap, onTimeout: () {
        if (identical(_speaking, done)) _speaking = null;
      });
      return null;
    } catch (e, st) {
      reportCaught(e, st, reason: 'speaking Japanese text and waiting');
      return _speechFailed(e);
    }
  }

  static String _speechFailed(Object e) {
    final msg = e.toString();
    return 'Speech failed: ${msg.length > 140 ? msg.substring(0, 140) : msg}';
  }

  /// Stops the voice and releases the [speakAndWait] that was waiting when the stop was
  /// called. 🚨 That waiter is captured BEFORE the await: a speakAndWait that starts while the
  /// platform stop is still in flight is a new utterance, and releasing it here would let its
  /// caller open the microphone over its own voice. The lifecycle callers do not await this.
  Future<void> stopSpeaking() async {
    final s = _speaking;
    try {
      await _tts.stop();
    } catch (e, st) {
      reportCaught(e, st, reason: 'stopping the Japanese voice');
    }
    if (s != null && !s.isCompleted) s.complete();
    if (identical(_speaking, s)) _speaking = null;
  }

  /// Asks for the microphone and initialises the recogniser. RECORD_AUDIO is already declared in
  /// the manifest and NSMicrophoneUsageDescription in Info.plist; this is the runtime half.
  ///
  /// 🚨 On web, permission_handler is NOT the right gate and asking it here would block us: the
  /// browser owns the microphone prompt and raises it from `getUserMedia` when the recogniser
  /// starts. Skipping straight to initialise is what lets Chrome ask properly.
  /// 🚨 Permission is re-checked every time, not cached. Revoking the microphone in Settings
  /// while the app is backgrounded used to leave `_sttReady` true, so this reported success
  /// and the drill then sat through its whole timeout for an answer that could never arrive.
  Future<bool> prepareMic() async {
    if (!await _micPermission()) {
      lastError = 'Microphone permission is off for HabitCrafts.';
      return false;
    }
    if (_sttReady) return true;
    _sttReady = await _stt.initialize(onError: _onSttError);
    if (!_sttReady) {
      lastError ??= 'Speech recognition is unavailable on this device.';
      // On the web the recognizer fails to start only where the page has none.
      _downgrade(SpeechSupport.noRecognizer);
    }
    return _sttReady;
  }

  /// The pending listen's hypotheses, or null when no listen is waiting.
  Completer<List<String>>? _pending;

  /// Bumped by every [listenOnce] and [cancel]. A listen whose token is stale is over.
  int _listenToken = 0;

  void _finishListen(List<String> heard) {
    final p = _pending;
    _pending = null;
    if (p != null && !p.isCompleted) p.complete(heard);
  }

  /// The pending listen's restart, set while it has heard no speech. It opens the recogniser
  /// again and returns true, or returns false when that listen is over or has heard speech.
  bool Function()? _restartBeforeSpeech;

  /// The pending listen's words heard so far, empty before speech. Null when no listen waits.
  List<String> Function()? _heardSoFar;

  /// A no-speech error ([isNoSpeech]) before any speech opens the recogniser again, so the
  /// listen never ends before the learner speaks (#88). Any other error ends the listen now
  /// rather than waiting out its cap. The words heard before the error are its answer, as
  /// when no final result comes after a stop, so an error that answers the stop (such as
  /// error_no_match) loses no speech. A language error drops them: the recogniser cannot
  /// take Japanese. [lastError] is set only when the listen ends with nothing heard. The
  /// plugin does not cancel on an error (`cancelOnError` is false), so [listenOnce] stops
  /// the recogniser when the listen ends here.
  void _onSttError(String code) {
    final restart = _restartBeforeSpeech;
    if (restart != null && isNoSpeech(code) && restart()) return;
    final unsupported = isLanguageUnsupported(code);
    final heard = unsupported
        ? const <String>[]
        : _heardSoFar?.call() ?? const <String>[];
    if (heard.isEmpty) lastError = describeError(code);
    if (unsupported) _downgrade(SpeechSupport.noJapanese);
    _finishListen(heard);
  }

  /// Whether the recognizer's raw error [code] says it heard no speech, on the phone or the
  /// web. Before speech this only means the learner has not started yet.
  static bool isNoSpeech(String code) => const {
        'error_speech_timeout',
        'error_no_match',
        'no-speech',
      }.contains(code.trim().toLowerCase());

  /// How long a quiet stretch after speech lasts before the listen ends (#88). The wait
  /// starts at the newest words heard, never when the microphone opens, so a learner who
  /// takes a moment to begin is not cut off. Three seconds, as a say card waits.
  static const Duration silenceAfterSpeech = Duration(seconds: 3);

  /// The longest one listen runs, speech or not. Twenty seconds, as a say card's cap.
  static const Duration listenCap = Duration(seconds: 20);

  /// How long a listen waits for the final result after it asks the recognizer to stop.
  /// Past it, the words heard so far are the answer.
  static const Duration finalGrace = Duration(seconds: 2);

  /// Whether the recognizer's raw error [code] says it cannot take Japanese.
  static bool isLanguageUnsupported(String code) => const {
        'error_language_not_supported',
        'error_language_unavailable',
        'language-not-supported',
      }.contains(code.trim().toLowerCase());

  /// Listens once and judges against [expectedKana]. Always reports what was heard. A [cancel]
  /// while it listens ends it at once with an empty, unverified result.
  ///
  /// 🚨 THE END RULE (#88): the listen ends [silenceAfterSpeech] after the newest words
  /// heard, or at [limit], never on silence before speech. A no-speech error before speech
  /// opens the recognizer again. To end, the service asks the recognizer to stop, which hands
  /// over its final result; with none after [finalGrace], the words heard so far are judged.
  Future<SpeechResult> listenOnce({
    required String expectedKana,
    List<String> kanjiForms = const [],
    Duration limit = listenCap,
  }) async {
    const nothing = SpeechResult('', Judgement.unverified);
    final token = ++_listenToken;
    _finishListen(const []); // an older listen still waiting is over
    lastError = null;
    if (!await prepareMic()) return nothing;
    // Cancelled during the permission prompt.
    if (token != _listenToken) return nothing;

    final done = _pending = Completer<List<String>>();
    level.value = 0;

    bool current() => identical(_pending, done);
    List<String> spoken(List<String> alternates) => [
          for (final a in alternates)
            if (a.trim().isNotEmpty) a
        ];

    // The newest words heard so far, empty until the learner speaks.
    var said = const <String>[];
    var ending = false;
    var stopped = false;
    Timer? silence;
    Timer? grace;

    // Ends the listen on what it heard: nothing yet ends it at once, else the recognizer is
    // asked for its final result, and the words so far stand in if none comes.
    void end() {
      if (ending || !current()) return;
      ending = true;
      silence?.cancel();
      if (said.isEmpty) {
        _finishListen(const []);
        return;
      }
      grace = Timer(finalGrace, () {
        if (current()) _finishListen(said);
      });
      stopped = true;
      unawaited(_stt.stop().catchError((Object e, StackTrace st) {
        reportCaught(e, st, reason: 'asking the speech recogniser to finish');
      }));
    }

    final cap = Timer(limit, end);

    Future<void> open() => _stt.listen(
          listenFor: limit,
          onLevel: _onLevel,
          onPartial: (alternates) {
            final words = spoken(alternates);
            if (!current() || ending || words.isEmpty) return;
            said = words;
            silence?.cancel();
            silence = Timer(silenceAfterSpeech, end);
          },
          onFinal: (alternates) {
            final words = spoken(alternates);
            if (current()) _finishListen(words.isEmpty ? said : words);
          },
        );

    bool restart() {
      if (!current() || ending || said.isNotEmpty || !cap.isActive) {
        return false;
      }
      unawaited(open().catchError((Object e, StackTrace st) {
        reportCaught(e, st, reason: 'reopening the speech recogniser');
        if (current()) _finishListen(const []);
      }));
      return true;
    }

    List<String> heardSoFar() => said;

    _restartBeforeSpeech = restart;
    _heardSoFar = heardSoFar;

    final List<String> heard;
    try {
      // Off the web this returns false immediately and the recogniser's own callback is the
      // only source. Failure is not worth surfacing: the indicator just stays still.
      await _levelTap.start(_onLevel);
      if (token == _listenToken) await open();
      // The cap and the grace end the listen first. This bound is only a backstop.
      heard = await done.future.timeout(
          limit + finalGrace + const Duration(seconds: 1),
          onTimeout: () => said);
      // 🚨 The attempt token: after a cancel the recogniser may already belong to a newer
      // listen, and stopping it here would end that one instead. This stop is also the only
      // thing that closes the recogniser after an error: the plugin does not cancel on one.
      if (token == _listenToken && !stopped) await _stt.stop();
    } finally {
      cap.cancel();
      silence?.cancel();
      grace?.cancel();
      if (identical(_restartBeforeSpeech, restart)) _restartBeforeSpeech = null;
      if (identical(_heardSoFar, heardSoFar)) _heardSoFar = null;
      if (identical(_pending, done)) _pending = null;
      // 🚨 In a finally because the tap holds a live getUserMedia track. If `listen` throws,
      // an early return would leave it polling and the browser's recording light on with no
      // control left to switch it off. A stale listen leaves the tap alone only while a newer
      // listen owns it (`_pending` is then that listen's completer). With no newer listen the
      // stale one still stops it: [cancel] may have run while `start` was awaiting
      // getUserMedia, when there was no stream or poll yet to stop. The stop is idempotent.
      if (token == _listenToken || _pending == null) {
        await _levelTap.stop();
        level.value = 0;
      }
    }

    if (token != _listenToken || heard.isEmpty) return nothing;

    // Best verdict across all hypotheses: a correct kana alternate should win even when
    // the top hypothesis came back as kanji.
    var best = Judgement.unverified;
    const rank = {
      Judgement.correct: 3,
      Judgement.close: 2,
      Judgement.unverified: 1,
      Judgement.wrong: 0,
    };
    for (final h in heard) {
      final j = judge(h, expectedKana, kanjiForms: kanjiForms);
      if (rank[j]! > rank[best]!) best = j;
    }
    return SpeechResult(heard.first, best);
  }

  /// Ends the current listen. Its pending [listenOnce] completes at once with an empty,
  /// unverified result, and its attempt token goes stale.
  Future<void> cancel() async {
    _listenToken++;
    _finishListen(const []);
    try {
      await _stt.cancel();
    } catch (e, st) {
      reportCaught(e, st, reason: 'cancelling the speech recogniser');
    }
    // 🚨 Must also release our own stream. The Web Audio tap holds a getUserMedia track,
    // and leaving it open keeps the browser's recording indicator lit after Stop.
    await _levelTap.stop();
    level.value = 0;
  }

  /// The recogniser's raw error code (`error_no_match`, `no-speech`, ...) as a plain sentence.
  /// A code nobody listed still gets a sentence, never the code itself.
  static String describeError(String code) {
    switch (code.trim().toLowerCase()) {
      case 'error_permission':
      case 'error_insufficient_permissions':
      case 'not-allowed':
      case 'service-not-allowed':
        return 'Microphone permission is off for HabitCrafts.';
      case 'error_no_match':
      case 'error_speech_timeout':
      case 'no-speech':
        return 'No speech was recognised. Try again a little closer to the microphone.';
      case 'error_network':
      case 'error_network_timeout':
      case 'network':
        return 'Speech recognition needs the internet and could not reach it.';
      case 'error_server':
      case 'error_server_disconnected':
      case 'error_too_many_requests':
        return 'The speech recogniser did not answer. Try again in a moment.';
      case 'error_audio':
      case 'audio-capture':
        return 'The microphone could not be opened.';
      case 'error_busy':
      case 'error_recognizer_busy':
        return 'The speech recogniser is busy. Try again in a moment.';
      case 'error_language_not_supported':
      case 'error_language_unavailable':
      case 'language-not-supported':
        return 'Japanese speech recognition is not installed on this device.';
      case 'error_client':
      case 'aborted':
        return 'Listening stopped before an answer came back.';
      default:
        return 'Speech recognition stopped with a problem. Try again.';
    }
  }

  // --- judging -------------------------------------------------------------

  static final RegExp _kanji = RegExp(r'[一-鿿]');
  static final RegExp _noise = RegExp(r'[\s、。・「」！？,.!?]');

  /// One `{reading}` bracket of a kanji form written with its readings.
  static final RegExp _reading = RegExp(r'\{[^{}]*\}');

  /// One kanji word of such a form with its reading: `痛{いた}` is 痛 and いた.
  static final RegExp _readWord = RegExp(r'([一-鿿々]+)\{([^{}]*)\}');

  /// Is [heardForm], a normalised transcript, the kanji form [raw] with each kanji word
  /// written either in its kanji or in its reading? A recogniser mixes the two freely:
  /// `頭{あたま}が 痛{いた}いです` is 頭が痛いです, 頭がいたいです, あたまが痛いです and
  /// あたまがいたいです. A form with no reading has one spelling, its own. A bracket that
  /// follows no kanji is dropped, as the overlap check drops it.
  static bool _readsAs(String heardForm, String raw) {
    String plain(int from, int to) => RegExp.escape(
        normalise(raw.substring(from, to).replaceAll(_reading, '')));
    final pattern = StringBuffer('^');
    var end = 0;
    for (final m in _readWord.allMatches(raw)) {
      pattern
        ..write(plain(end, m.start))
        ..write('(?:${RegExp.escape(normalise(m[1]!))}')
        ..write('|${RegExp.escape(normalise(m[2]!))})');
      end = m.end;
    }
    pattern
      ..write(plain(end, raw.length))
      ..write(r'$');
    return RegExp(pattern.toString()).hasMatch(heardForm);
  }

  /// Katakana to hiragana, punctuation and spacing removed, long marks folded. Enough to compare
  /// two kana spellings of the same word; NOT a reading conversion.
  static String normalise(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x30A1 && r <= 0x30F6) {
        b.writeCharCode(r - 0x60); // katakana -> hiragana
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString().replaceAll(_noise, '').replaceAll('ー', '');
  }

  /// 🚨 Returns `unverified`, never `wrong`, when the transcript contains kanji and matches none
  /// of [kanjiForms]. See the header: without a reading dictionary such a transcript cannot be
  /// compared to kana, and marking an unknowable answer wrong is worse than admitting we cannot
  /// tell. `wrong` comes back only for a transcript with no kanji, so a caller that must never
  /// mark a correct answer wrong also checks that the transcript is plain kana (digits and Latin
  /// letters reach `wrong` too).
  static Judgement judge(
    String heard,
    String expectedKana, {
    List<String> kanjiForms = const [],
  }) {
    if (heard.trim().isEmpty) return Judgement.unverified;

    // 🚨 THE KANJI ANSWER. Most Japanese nouns are written in pure kanji with no
    // okurigana (鞄, 山, 花瓶, 美術館), so the recogniser returns a form the hiragana
    // answer cannot be compared with -- and the subsequence bridge below, which relies on
    // okurigana, cannot help. Readings from EDICT2 close that gap: the word's own kanji
    // spellings ship alongside its kana, so a kanji transcript is now an exact lookup
    // rather than a guess. A grammar sentence passes its kanji version the same way.
    // Words with no kanji form (katakana loanwords) simply carry an
    // empty list and fall through to the kana paths.
    //
    // Both sides go through normalise() first, so a sentence's spaces and 。 (the grammar
    // kanji versions carry both, the recogniser returns neither) do not turn an exact
    // match into a partial one. A form written with its readings (`頭{あたま}が`, a
    // sentence's speech-only kanji form) drops them first: the recogniser prints no reading.
    //
    // Every form is tried for an exact match before any form is tried for an overlap. A
    // vocabulary card passes a form with its context and one without (頭が痛いです, 痛いです),
    // and the longer holds the shorter, so an overlap with the form listed first must not
    // hide an exact match with the one listed after it. An exact match takes each kanji
    // word of a form in its kanji or in its reading (_readsAs).
    //
    // 🚨 The answer's own kana is tried before any overlap too. A card may pass only a form
    // with its context (かけます with 電話をかけます), and that form holds the card's kana, so
    // the overlap pass would call the card's exact answer close.
    final heardForm = normalise(heard);
    final h = heardForm;
    final e = normalise(expectedKana);
    if (heardForm.isNotEmpty) {
      // Each form with its plain kanji surface. A form with no surface is skipped.
      final forms = {
        for (final raw in kanjiForms)
          if (normalise(raw.replaceAll(_reading, '')).isNotEmpty)
            raw: normalise(raw.replaceAll(_reading, '')),
      };
      for (final raw in forms.keys) {
        if (_readsAs(heardForm, raw)) return Judgement.correct;
      }
      if (h == e) return Judgement.correct;
      for (final k in forms.values) {
        if (heardForm.contains(k) || k.contains(heardForm)) {
          return Judgement.close;
        }
      }
    }

    if (h.isEmpty || e.isEmpty) return Judgement.unverified;
    if (h.contains(e) || e.contains(h)) return Judgement.close;

    // KANA-SUBSEQUENCE BRIDGE. A kanji transcript still carries its okurigana, and
    // those kana appear IN ORDER within the expected reading:
    //     引き出し -> き, し     inside ひきだし  (ひ[き]だ[し])
    //     決めます -> めます     inside きめます
    // So: the heard kana must be an in-order subsequence of the expected kana, and the
    // kanji must plausibly account for the gap (1 to 4 kana each).
    //
    // 🚨 Requires at least one kana. A pure-kanji transcript (美術館, 山) carries no
    // evidence at all -- 山 against あさ is "1 kanji, 2 kana", which is just as
    // plausible as the right answer. Those stay unverified for the person to mark,
    // because a rule that accepts them would accept anything of the right length.
    if (_kanji.hasMatch(heard)) {
      final heardKana = h.replaceAll(_kanji, '');
      if (heardKana.isNotEmpty && _isSubsequence(heardKana, e)) {
        final missing = e.length - heardKana.length;
        final kanjiCount = heard.length - heard.replaceAll(_kanji, '').length;
        if (missing >= kanjiCount && missing <= kanjiCount * 4) {
          return Judgement.close;
        }
      }
      return Judgement.unverified;
    }

    return _similar(h, e) >= 0.7 ? Judgement.close : Judgement.wrong;
  }

  /// Are all of [needle]'s characters present in [hay], in order?
  static bool _isSubsequence(String needle, String hay) {
    var i = 0;
    for (var j = 0; j < hay.length && i < needle.length; j++) {
      if (needle[i] == hay[j]) i++;
    }
    return i == needle.length;
  }

  static double _similar(String a, String b) {
    if (a == b) return 1;
    final d = _levenshtein(a, b);
    final n = a.length > b.length ? a.length : b.length;
    return n == 0 ? 1 : 1 - d / n;
  }

  static int _levenshtein(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var m = prev[j] + 1;
        if (cur[j - 1] + 1 < m) m = cur[j - 1] + 1;
        if (prev[j - 1] + cost < m) m = prev[j - 1] + cost;
        cur[j] = m;
      }
      prev = cur;
    }
    return prev[b.length];
  }
}
