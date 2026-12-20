// Role voices in a lesson (plan 2026-12-16-sheet-upload-and-extraction, Task 6, D6, PIN-6).
//
// A lesson try on the learner's own sheet plays the voice file that
// firebase/sheet_functions/voices.js cached under the sheet, in its role voice, and falls
// back to device speech when no file is there. The file keys match the server's: the same
// literal keys sit in firebase/sheet_functions/voices.test.js.

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart';
import 'package:habit_craft/quiet_room/lessons/role_audio.dart';

import 'caught_capture.dart';

const _uid = 'u1';
const _sheet = 'abcDEF123';

final Map<String, Object?> _doc = {
  'sheets': [
    {
      'id': _sheet,
      'title': 'At the shop',
      'items': [
        {'kind': 'word', 'surface': '水', 'kana': 'みず', 'en': 'water'},
      ],
      'examples': [
        {'text': 'いらっしゃいませ。', 'en': 'Welcome.', 'speaker': 'staff'},
        {'text': '水{みず}を ください。', 'en': 'Water, please.', 'speaker': 'you'},
        {'text': '水{みず}を 飲{の}みます。', 'en': 'I drink water.'},
      ],
      'patterns': [],
      'tables': [],
    }
  ],
};

Lesson _lesson() {
  final sheets = buildLeanSheets(LeanDoc.fromJson(_doc));
  final lesson = sheets.single.lessons.firstWhere((l) =>
      l.tries.any((t) => t.kind == TryKind.rolePlay && t.speaker == 'staff'));
  return lesson;
}

LessonTry _try(Lesson lesson, bool Function(LessonTry) test) =>
    lesson.tries.firstWhere(test);

// The printed sentences of the pattern sheet, as voices.js keys them.
const _staffText = '水{みず}を 飲{の}みますか。';
const _youText = '水{みず}を ください。';
const _narratorText = 'お茶{ちゃ}を 飲{の}みます。';

/// A sheet whose pattern key を a `staff` line, a `you` line and a narrator line all hold,
/// so the pattern blanks each of them.
final Map<String, Object?> _patternDoc = {
  'sheets': [
    {
      'id': _sheet,
      'title': 'At the shop',
      'items': [
        {'kind': 'word', 'surface': '水', 'kana': 'みず', 'en': 'water'},
      ],
      'examples': [
        {'text': _staffText, 'en': 'Do you drink water?', 'speaker': 'staff'},
        {'text': _youText, 'en': 'Water, please.', 'speaker': 'you'},
        {'text': _narratorText, 'en': 'I drink tea.'},
      ],
      'patterns': [
        {'pattern': 'N を V', 'explain': 'を marks the object.', 'key': 'を'},
      ],
      'tables': [],
    }
  ],
};

Lesson _patternLesson() => buildLeanSheets(LeanDoc.fromJson(_patternDoc))
    .single
    .lessons
    .firstWhere((l) => l.tries.any((t) => t.kind == TryKind.fillKey));

/// The fill-the-key try of [lesson] whose English is [en].
LessonTry _fill(Lesson lesson, String en) =>
    _try(lesson, (t) => t.kind == TryKind.fillKey && t.en == en);

String _path(RoleVoice role, String printed, {bool slow = false}) =>
    voicePath(_uid, _sheet, role, printed, slow: slow);

/// A fake Storage and player: [files] are the paths with a cached voice.
class _Fake {
  _Fake(this.files);

  final Set<String> files;
  final List<String> looked = [];
  final List<String> played = [];
  final List<String> spoken = [];
  Object? lookupError;
  Object? playError;

  RoleAudio audio() => RoleAudio(
        uid: _uid,
        urlOf: (path) async {
          looked.add(path);
          if (lookupError != null) throw lookupError!;
          return files.contains(path) ? 'https://storage.test/$path' : null;
        },
        play: (url) async {
          if (playError != null) throw playError!;
          played.add(url);
        },
        fallback: (text) async {
          spoken.add(text);
          return null;
        },
      );
}

void main() {
  group('file keys', () {
    test('match the literals voices.test.js checks', () {
      expect(voiceKey('いらっしゃいませ。'), '25415ce1a28809c9');
      expect(voiceKey('水{みず}を 飲{の}みます。'), 'af29181b3d80d4bb');
      expect(voiceKey(''), '811c9dc5811c9dc5');
    });

    test('read the sentence as printed, without braces or spaces', () {
      expect(voiceKeyText('水{みず}を 飲{の}みます。'), '水を飲みます。');
      expect(voiceKey('水を 飲みます。'), voiceKey('水{みず}を 飲{の}みます。'));
      expect(voiceKey('水を飲みます。'), isNot(voiceKey('水を飲みました。')));
    });

    test('name a role voice file under the sheet, and its slow copy', () {
      final key = voiceKey('いらっしゃいませ。');
      expect(voicePath(_uid, _sheet, RoleVoice.staff, 'いらっしゃいませ。'),
          'users/u1/sheets/abcDEF123/voices/staff-$key.mp3');
      expect(voicePath(_uid, _sheet, RoleVoice.staff, 'いらっしゃいませ。', slow: true),
          'users/u1/sheets/abcDEF123/voices/staff-$key-slow.mp3');
      expect(roleVoiceOf('staff'), RoleVoice.staff);
      expect(roleVoiceOf('you'), RoleVoice.you);
      expect(roleVoiceOf(null), RoleVoice.narrator);
    });

    test('a lean file of several sheets keeps its voices under the material',
        () {
      expect(voiceFolders('abcDEF123'), ['abcDEF123']);
      expect(voiceFolders('abcDEF123-2'), ['abcDEF123-2', 'abcDEF123']);
    });
  });

  group('voiceLineOf', () {
    test('names the example line and speaker a try voices', () {
      final lesson = _lesson();
      final staff = _try(
          lesson, (t) => t.kind == TryKind.rolePlay && t.speaker == 'staff');
      expect(
          voiceLineOf(lesson, voiceTextOf(staff)),
          const VoiceLine(
              text: 'いらっしゃいませ。', line: 'いらっしゃいませ。', speaker: 'staff'));
      final built = _try(lesson, (t) => t.kind == TryKind.buildTiles);
      final line = voiceLineOf(lesson, voiceTextOf(built))!;
      expect(line.speaker, isNull);
      expect(voiceKey(line.line), voiceKey('水{みず}を 飲{の}みます。'));
    });

    test('a you line keys its file by its printed sentence, not its kana', () {
      final lesson = _lesson();
      final you =
          _try(lesson, (t) => t.kind == TryKind.rolePlay && t.speaker == 'you');
      final line = voiceLineOf(lesson, voiceTextOf(you))!;
      expect(line.text, 'みずを ください。');
      expect(voiceKey(line.line), voiceKey('水{みず}を ください。'));
    });

    test('a word is no example line', () {
      final lesson = _lesson();
      expect(voiceLineOf(lesson, 'みず'), isNull);
      expect(voiceLineOf(lesson, ''), isNull);
    });

    test('the pattern sheet blanks each line before its own try', () {
      final lesson = _patternLesson();
      final kinds = [
        for (final t in lesson.tries)
          if (voicesExampleLine(t)) (t.kind, t.speaker, t.en),
      ];
      expect(kinds, [
        (TryKind.fillKey, null, 'Do you drink water?'),
        (TryKind.rolePlay, 'staff', 'Do you drink water?'),
        (TryKind.fillKey, null, 'Water, please.'),
        (TryKind.rolePlay, 'you', 'Water, please.'),
        (TryKind.fillKey, null, 'I drink tea.'),
        (TryKind.buildTiles, null, 'I drink tea.'),
      ]);
    });

    test('a staff line a pattern blanks keeps its staff voice', () {
      final lesson = _patternLesson();
      final fill = _fill(lesson, 'Do you drink water?');
      final staff = _try(
          lesson, (t) => t.kind == TryKind.rolePlay && t.speaker == 'staff');
      // The two tries say the same text, and the fill-the-key try comes first.
      expect(voiceTextOf(fill), voiceTextOf(staff));
      final line = voiceLineOf(lesson, voiceTextOf(fill))!;
      expect(line.speaker, 'staff');
      expect(_path(roleVoiceOf(line.speaker), line.line),
          _path(RoleVoice.staff, _staffText));
    });

    test('a you line a pattern blanks takes the you voice from both tries', () {
      final lesson = _patternLesson();
      final fill = _fill(lesson, 'Water, please.');
      final you =
          _try(lesson, (t) => t.kind == TryKind.rolePlay && t.speaker == 'you');
      // The role-play try says the kana, so the fill-the-key text matches no role-play
      // voice text.
      expect(voiceTextOf(fill), isNot(voiceTextOf(you)));
      for (final text in [voiceTextOf(fill), voiceTextOf(you)]) {
        final line = voiceLineOf(lesson, text)!;
        expect(line.text, text);
        expect(line.speaker, 'you');
        expect(_path(roleVoiceOf(line.speaker), line.line),
            _path(RoleVoice.you, _youText));
      }
    });

    test('a narrator line a pattern blanks stays a narrator line', () {
      final lesson = _patternLesson();
      final fill = _fill(lesson, 'I drink tea.');
      final built = _try(lesson, (t) => t.kind == TryKind.buildTiles);
      for (final text in [voiceTextOf(fill), voiceTextOf(built)]) {
        final line = voiceLineOf(lesson, text)!;
        expect(line.speaker, isNull);
        expect(_path(roleVoiceOf(line.speaker), line.line),
            _path(RoleVoice.narrator, _narratorText));
      }
    });

    test('a role-play try of another item lends no speaker', () {
      const fill = LessonTry(
          kind: TryKind.fillKey,
          itemId: 's.p0',
          format: null,
          prompt: 'お茶$kKeyBlank 飲みます。',
          answer: 'を');
      const other = LessonTry(
          kind: TryKind.rolePlay,
          itemId: 's.e1',
          format: null,
          prompt: 'お茶を  飲みます。',
          answer: 'おちゃを  のみます。',
          speaker: 'you');
      const lesson = Lesson(
          sheetId: _sheet,
          number: 1,
          items: [],
          tries: [fill, other],
          minutes: 1);
      final text = voiceTextOf(fill);
      // The same printed sentence, though not the same text: the spaces differ.
      expect(text, isNot(other.prompt));
      expect(voiceKeyText(text), voiceKeyText(other.prompt));
      expect(voiceLineOf(lesson, text),
          VoiceLine(text: text, line: text, speaker: null));
    });
  });

  group('RoleAudio', () {
    const line =
        VoiceLine(text: 'いらっしゃいませ。', line: 'いらっしゃいませ。', speaker: 'staff');
    final normal = voicePath(_uid, _sheet, RoleVoice.staff, line.line);
    final slow =
        voicePath(_uid, _sheet, RoleVoice.staff, line.line, slow: true);

    test('plays the cached role voice file', () async {
      final fake = _Fake({normal});
      expect(await fake.audio().say(_sheet, line), isNull);
      expect(fake.played, ['https://storage.test/$normal']);
      expect(fake.spoken, isEmpty);
    });

    test('plays the slow copy when asked', () async {
      final fake = _Fake({normal, slow});
      await fake.audio().say(_sheet, line, slow: true);
      expect(fake.played, ['https://storage.test/$slow']);
    });

    test('falls back to device speech when no file is cached', () async {
      final fake = _Fake({});
      await fake.audio().say(_sheet, line);
      expect(fake.played, isEmpty);
      expect(fake.spoken, ['いらっしゃいませ。']);
    });

    test('finds a later sheet of the lean file under its material', () async {
      final fake = _Fake({normal});
      await fake.audio().say('$_sheet-2', line);
      expect(fake.played, ['https://storage.test/$normal']);
    });

    test('looks a file up once, then plays it from the kept address', () async {
      final fake = _Fake({normal});
      final audio = fake.audio();
      await audio.say(_sheet, line);
      await audio.say(_sheet, line);
      expect(fake.looked, [normal]);
      expect(fake.played.length, 2);
    });

    test('a failed lookup or play is reported and falls back to device speech',
        () async {
      final caught = CaughtCapture();
      final fake = _Fake({normal})..lookupError = StateError('network');
      await fake.audio().say(_sheet, line);
      expect(fake.spoken, ['いらっしゃいませ。']);
      final played = _Fake({normal})..playError = StateError('no output');
      await played.audio().say(_sheet, line);
      expect(played.spoken, ['いらっしゃいませ。']);
      expect(caught.reasons, ['role voice lookup', 'role voice play']);
    });
  });

  group('roleSpeak', () {
    test('a lesson try plays its role voice, and a word plays device speech',
        () async {
      final lesson = _lesson();
      final staff = _try(
          lesson, (t) => t.kind == TryKind.rolePlay && t.speaker == 'staff');
      final normal = voicePath(_uid, _sheet, RoleVoice.staff, 'いらっしゃいませ。');
      final fake = _Fake({normal});
      final speak = roleSpeak(lesson: lesson, audio: fake.audio());
      await speak(voiceTextOf(staff));
      await speak('みず');
      expect(fake.played, ['https://storage.test/$normal']);
      expect(fake.spoken, ['みず']);
    });

    test(
        'a line a pattern blanks looks up its speaker voice, as voices.js files it',
        () async {
      final lesson = _patternLesson();
      // The files voices.js renders: one per example, in the example's role voice.
      final staff = _path(RoleVoice.staff, _staffText);
      final you = _path(RoleVoice.you, _youText);
      final narrator = _path(RoleVoice.narrator, _narratorText);
      expect(staff, contains('/voices/staff-'));
      final fake = _Fake({staff, you, narrator});
      final speak = roleSpeak(lesson: lesson, audio: fake.audio());
      final rolePlayStaff = _try(
          lesson, (t) => t.kind == TryKind.rolePlay && t.speaker == 'staff');
      await speak(voiceTextOf(_fill(lesson, 'Do you drink water?')));
      await speak(voiceTextOf(_fill(lesson, 'Water, please.')));
      await speak(voiceTextOf(_fill(lesson, 'I drink tea.')));
      await speak(voiceTextOf(rolePlayStaff));
      expect(fake.looked, [staff, you, narrator]);
      expect(fake.played, [
        for (final path in [staff, you, narrator, staff])
          'https://storage.test/$path',
      ]);
      expect(fake.spoken, isEmpty);
    });

    test('a second play of the same line in a row plays its slow copy',
        () async {
      final lesson = _lesson();
      final built = _try(lesson, (t) => t.kind == TryKind.buildTiles);
      final text = voiceTextOf(built);
      final normal = voicePath(_uid, _sheet, RoleVoice.narrator, text);
      final slow =
          voicePath(_uid, _sheet, RoleVoice.narrator, text, slow: true);
      final fake = _Fake({normal, slow});
      final speak = roleSpeak(lesson: lesson, audio: fake.audio());
      await speak(text);
      await speak(text);
      await speak(text);
      expect(fake.played, [
        'https://storage.test/$normal',
        'https://storage.test/$slow',
        'https://storage.test/$normal',
      ]);
    });

    test('a course sheet or a signed-out learner keeps the session speech', () {
      final lesson = _lesson();
      final course = LessonSheet(
          id: 'L02', number: 2, title: '', lessons: [lesson], own: false);
      final own = LessonSheet(
          id: _sheet, number: null, title: '', lessons: [lesson], own: true);
      expect(lessonSpeak(lesson, course, uid: _uid), isNull);
      expect(lessonSpeak(lesson, null, uid: _uid), isNull);
      expect(lessonSpeak(lesson, own, uid: null), isNull);
    });
  });
}
