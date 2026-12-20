// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The role voices of a learner's own sheet in a lesson (plan
// 2026-12-16-sheet-upload-and-extraction, Task 6, D6, PIN-6).
//
// After Looks right, firebase/sheet_functions/voices.js renders each example line of the
// sheet once in its role voice, plus a slow copy, and caches the files under the sheet:
// `users/{uid}/sheets/{id}/voices/{role}-{key}.mp3` and `{role}-{key}-slow.mp3`. The key
// ([voiceKey]) hashes the line as printed, braces and spaces dropped ([voiceKeyText]), the
// same way voices.js does. Both tests check the same literal keys.
//
// * A lesson try that says an example line ([voiceLineOf] in lesson_tries.dart) plays its
//   cached file in the line's role voice ([RoleAudio]).
// * A word, a course sheet, a line with no cached file, or a lookup or play that fails
//   plays through device speech, as every voice did before (`SpeechService`).
// * Playing the same line twice in a row plays its slow copy the second time ([roleSpeak]).
//
// Every Firebase client is a parameter, so a plain test reaches all of it.

import 'dart:async';
import 'dart:convert' show utf8;

import 'package:firebase_storage/firebase_storage.dart';
import 'package:just_audio/just_audio.dart';

import '../../components/pages/quiet_room_mastery/probe_widgets.dart'
    show SpeakText;
import '../../components/pages/quiet_room_practice/speech_service.dart'
    show SpeechService;
import '../course_source_firebase.dart' show signedInUid;
import '../report_caught.dart';
import '../sheets/sheet_upload.dart' show sheetFolder;
import 'lesson_model.dart';
import 'lesson_tries.dart';

/// The folder of a sheet's voice files: `VOICE_FOLDER` in voices.js.
const String kVoiceFolder = 'voices';

/// How long the lookup of one voice file may take before the line plays device speech.
const Duration kVoiceLookupTimeout = Duration(seconds: 5);

/// The longest a voice file may play before the session takes the voice as said.
const Duration kVoicePlayCap = Duration(seconds: 30);

/// The role voice of a line: `ROLE_VOICES` in voices.js.
enum RoleVoice { staff, you, narrator }

/// The role voice of [speaker]: `staff` or `you`, else the narrator.
RoleVoice roleVoiceOf(String? speaker) => switch (speaker) {
      'staff' => RoleVoice.staff,
      'you' => RoleVoice.you,
      _ => RoleVoice.narrator,
    };

final RegExp _spaces = RegExp(r'\s+');

/// [text] as the file key reads it: as printed, braces dropped ([plainOf]), and every space
/// dropped. `voiceText` in voices.js reads a line the same way.
String voiceKeyText(String text) => plainOf(text).replaceAll(_spaces, '');

/// FNV-1a, 32 bits, over [bytes]. The multiply is split so no product passes 2^53, so the
/// web build gets the same key as the phone.
int _fnv1a(Iterable<int> bytes) {
  var h = 0x811c9dc5;
  for (final b in bytes) {
    h = (h ^ b) & 0xffffffff;
    // h * 0x01000193 = h * 2^24 + h * 0x193, modulo 2^32.
    h = (((h << 24) & 0xffffffff) + h * 0x193) & 0xffffffff;
  }
  return h;
}

String _hex(int h) => h.toRadixString(16).padLeft(8, '0');

/// The file key of [text]: FNV-1a over the UTF-8 bytes of [voiceKeyText], then over them
/// reversed, 16 hex digits. `voiceKey` in voices.js computes the same key.
String voiceKey(String text) {
  final bytes = utf8.encode(voiceKeyText(text));
  return _hex(_fnv1a(bytes)) + _hex(_fnv1a(bytes.reversed));
}

/// The Storage path of [line]'s voice file in [role] under the sheet folder [sheetId], or of
/// its slow copy.
String voicePath(String uid, String sheetId, RoleVoice role, String line,
        {bool slow = false}) =>
    '${sheetFolder(uid, sheetId)}$kVoiceFolder/'
    '${role.name}-${voiceKey(line)}${slow ? '-slow' : ''}.mp3';

final RegExp _laterSheet = RegExp(r'^(.+)-\d+$');

/// The sheet folders that may hold the voices of the lesson sheet [sheetId]: its own, then,
/// for a later sheet of one lean file (`<material id>-2`, as extract.js numbers them), its
/// material's folder, where voices.js renders every sheet of the file.
List<String> voiceFolders(String sheetId) {
  final m = _laterSheet.firstMatch(sheetId);
  return [sheetId, if (m != null) m[1]!];
}

/// The download address of a Storage path, or null when no file is there.
typedef VoiceUrl = Future<String?> Function(String path);

/// Plays the audio at an address, and completes when it ends.
typedef PlayVoice = Future<void> Function(String url);

/// Plays the cached role voices of the account [uid]'s sheets, and device speech for a line
/// with none.
class RoleAudio {
  RoleAudio({
    required this.uid,
    required this.urlOf,
    required this.play,
    required this.fallback,
    this.timeout = kVoiceLookupTimeout,
  });

  /// The signed-in account's voices: Firebase Storage, one shared player, and
  /// `SpeechService` for device speech.
  factory RoleAudio.firebase(String uid) => RoleAudio(
        uid: uid,
        urlOf: (path) async {
          try {
            return await FirebaseStorage.instance.ref(path).getDownloadURL();
          } on FirebaseException catch (e) {
            if (e.code == 'object-not-found') return null;
            rethrow;
          }
        },
        play: _playUrl,
        fallback: SpeechService.instance.speak,
      );

  static AudioPlayer? _player;

  static Future<void> _playUrl(String url) async {
    final p = _player ??= AudioPlayer();
    await p.setUrl(url);
    await p.play().timeout(kVoicePlayCap, onTimeout: () {});
  }

  final String uid;
  final VoiceUrl urlOf;
  final PlayVoice play;
  final SpeakText fallback;
  final Duration timeout;

  /// The addresses found so far, by path, and null for a path with no file.
  final Map<String, String?> _found = {};

  /// Plays [line] of the lesson sheet [sheetId] in its role voice, or its slow copy, from
  /// the cached file. With no file, or when the lookup or the play fails (reported), it says
  /// the line through [fallback]. Returns null, or what [fallback] returns.
  Future<String?> say(String sheetId, VoiceLine line,
      {bool slow = false}) async {
    final role = roleVoiceOf(line.speaker);
    for (final folder in voiceFolders(sheetId)) {
      final path = voicePath(uid, folder, role, line.line, slow: slow);
      final String? url;
      try {
        url = _found.containsKey(path)
            ? _found[path]
            : (_found[path] = await urlOf(path).timeout(timeout));
      } catch (e, s) {
        reportCaught(e, s, reason: 'role voice lookup');
        break;
      }
      if (url == null) continue;
      try {
        await play(url);
        return null;
      } catch (e, s) {
        reportCaught(e, s, reason: 'role voice play');
        break;
      }
    }
    return fallback(line.text);
  }
}

/// The session's voice for [lesson]: each example line plays its cached role voice through
/// [audio], and any other text plays [RoleAudio.fallback]. The same line twice in a row plays
/// its slow copy the second time, then the normal one again.
SpeakText roleSpeak({required Lesson lesson, required RoleAudio audio}) {
  String? last;
  return (text) {
    final line = voiceLineOf(lesson, text);
    if (line == null) {
      last = null;
      return audio.fallback(text);
    }
    final slow = last == text;
    last = slow ? null : text;
    return audio.say(lesson.sheetId, line, slow: slow);
  };
}

/// The session's voice for [lesson] of [sheet]: [roleSpeak] on Firebase for a learner's own
/// sheet ([LessonSheet.own]) while an account [uid] is signed in (by default the signed-in
/// one), else null, so the session keeps its own device speech.
SpeakText? lessonSpeak(Lesson lesson, LessonSheet? sheet, {String? uid}) {
  if (sheet == null || !sheet.own) return null;
  final account = uid ?? signedInUid();
  if (account == null) return null;
  return roleSpeak(lesson: lesson, audio: RoleAudio.firebase(account));
}
