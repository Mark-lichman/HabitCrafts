// Tests for the lesson catalog (plan 2026-11-28-habitcrafts-standards-hardening, Task 2) and
// its course source (plan 2026-11-30-learning-mastery-build, Task 19, End state 12).
//
// An account's own course lives under that account, never in the repo (D4). The starter
// course in the app bundle is the other source (materials_test.dart). Every case here
// loads the small made-up course in test/fixtures/course/ through [AccountCourseSource],
// with a fake account (manifest plus files) and an in-memory device cache. The field groups
// pin what today's parsers read: the lesson, library, practice and item catalog code for
// `jp_lessons.json`, and the study kit and item catalog for `jp_grammar.json`. Counts are
// measured from the raw files on each run, never hard-coded. The source group pins the
// account behavior: the first load downloads, a later run opens offline from the cache,
// only a changed file downloads again, pictures come from the cache, and a second account
// never sees the first one's course.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show JpGrammarData;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';

import 'course_fixture.dart';

const _dir = 'test/fixtures/course';

Map<String, dynamic> _read(String name) =>
    json.decode(File('$_dir/$name').readAsStringSync()) as Map<String, dynamic>;

Uint8List _bytes(String name) => File('$_dir/$name').readAsBytesSync();

/// A 1x1 PNG, the bytes of every made-up picture.
final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

/// One account's course, as publish.py leaves it: the files and a manifest of hashes.
class _FakeAccount implements CourseRemote {
  _FakeAccount(this.uid) {
    put(kCourseLessonsFile, _bytes(kCourseLessonsFile), 'lessons-v1');
    put(kCourseGrammarFile, _bytes(kCourseGrammarFile), 'grammar-v1');
    for (final file in _pictureFiles) {
      putPicture(file, _png, 'pic-v1');
    }
  }

  final String uid;
  final Map<String, Uint8List> files = {};
  final Map<String, String> fileHashes = {};
  final Map<String, String> pictureHashes = {};

  /// False is offline: every read fails.
  bool online = true;

  /// True leaves the manifest read hanging, as a slow network does.
  bool hang = false;

  /// Every path downloaded, in order.
  final List<String> downloads = [];
  int manifestReads = 0;

  void put(String name, Uint8List bytes, String hash) {
    files[name] = bytes;
    fileHashes[name] = hash;
  }

  void putPicture(String file, Uint8List bytes, String hash) {
    files['img/$file'] = bytes;
    pictureHashes[file] = hash;
  }

  @override
  Future<CourseManifest?> manifest() async {
    manifestReads++;
    if (hang) return Completer<CourseManifest?>().future;
    if (!online) throw const SocketException('offline');
    if (fileHashes.isEmpty) return null;
    return CourseManifest.fromJson({
      'files': {...fileHashes},
      'pictures': {...pictureHashes},
      'publishedAt': 'ignored',
    });
  }

  /// No live upload here: course_live_sync_test.dart covers the manifest watch.
  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    if (!online) throw const SocketException('offline');
    final bytes = files[path];
    if (bytes == null) throw StateError('no $path on $uid');
    downloads.add(path);
    return bytes;
  }
}

/// A source over in-memory files per account, whose signed-in [uid] a test changes. It
/// holds the grammar file of [holdGrammarOf] until [gate] completes.
class _GatedSource implements CourseSource {
  _GatedSource(this.files, {required this.holdGrammarOf, required this.gate});

  final Map<String, Map<String, String>> files;
  final String holdGrammarOf;
  final Future<void> gate;
  String uid = 'alice';

  @override
  Object? get owner => uid;

  @override
  Future<String> readFile(String name) async {
    final who = uid;
    if (who == holdGrammarOf && name == kCourseGrammarFile) await gate;
    return files[who]![name]!;
  }

  @override
  ImageProvider picture(String file) =>
      throw UnimplementedError('no picture in this test');
}

/// A source of one account whose course a test replaces during a read: an upload seen by
/// the manifest watch. The read of [uploadAfterReading] takes the old text, then [next]
/// becomes the course and [changes] fires, and the read returns the old text.
class _UploadingSource implements CourseSource, CourseChanges {
  _UploadingSource(this.files,
      {required this.uploadAfterReading, required Map<String, String> next})
      : _next = next;

  Map<String, String> files;
  final String uploadAfterReading;
  Map<String, String>? _next;
  final StreamController<void> _changes =
      StreamController<void>.broadcast(sync: true);

  @override
  Object? get owner => 'alice';

  @override
  Stream<void> get changes => _changes.stream;

  @override
  void watch() {}

  @override
  Future<String> readFile(String name) async {
    final text = files[name]!;
    // A real read is never done in the call that starts it.
    await Future<void>.value();
    final next = _next;
    if (name == uploadAfterReading && next != null) {
      _next = null;
      files = next;
      _changes.add(null);
    }
    return text;
  }

  @override
  ImageProvider picture(String file) =>
      throw UnimplementedError('no picture in this test');

  Future<void> close() => _changes.close();
}

/// The picture files of the made-up course's words, read from its words file.
final List<String> _pictureFiles = [
  for (final l in _read(kCourseLessonsFile)['lessons'] as List)
    for (final w in (l as Map)['items'] as List)
      if ((w as Map)['image'] != null) (w['image'] as String).split('/').last,
];

/// One app run on one device: a fresh source over [cache], signed in as [uid].
AccountCourseSource _run(Map<String, _FakeAccount> accounts,
    Map<String, CourseCache> caches, String? Function() uid,
    {Duration timeout = const Duration(seconds: 10)}) {
  return AccountCourseSource(
    uid: uid,
    remote: (u) => accounts[u]!,
    cache: (u) async => caches[u]!,
    manifestTimeout: timeout,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final rawLessons = _read(kCourseLessonsFile);
  final rawGrammar = _read(kCourseGrammarFile);

  late _FakeAccount alice;
  late Map<String, _FakeAccount> accounts;
  late Map<String, CourseCache> caches;
  late AccountCourseSource source;

  setUp(() {
    alice = _FakeAccount('alice');
    accounts = {'alice': alice};
    caches = {'alice': MemoryCourseCache(keepsOffline: true)};
    source = _run(accounts, caches, () => 'alice');
    LessonCatalog.useSourceForTest(source);
  });

  tearDownAll(
      () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));

  group('jp_lessons.json', () {
    late JpLessonsDoc doc;
    setUp(() async => doc = await LessonCatalog.lessons());

    test('has lessons and words, counted against the raw file', () {
      final rawList = rawLessons['lessons'] as List;
      expect(doc.lessons, isNotEmpty);
      expect(doc.lessons.length, rawList.length);
      final words = [for (final l in doc.lessons) ...l.items];
      expect(words, isNotEmpty);
      expect(
          words.length,
          rawList.fold<int>(
              0, (n, l) => n + ((l as Map)['items'] as List).length));
      expect(doc.itemCount, words.length);
    });

    test('the words file header fields: course, lesson count, item count', () {
      expect(doc.course, isNotEmpty);
      expect(doc.course, rawLessons['course']);
      expect(doc.itemCount, rawLessons['itemCount']);
    });

    test('item count: the header wins, else the sum of the lesson items', () {
      final sum = doc.lessons.fold<int>(0, (n, l) => n + l.items.length);
      final noHeader = Map<String, Object?>.of(rawLessons)..remove('itemCount');
      expect(JpLessonsDoc.fromJson(noHeader).itemCount, sum);
      final header = Map<String, Object?>.of(rawLessons)
        ..['itemCount'] = sum + 7;
      expect(JpLessonsDoc.fromJson(header).itemCount, sum + 7);
    });

    test('the lesson page fields: lesson numbers and missing lessons', () {
      for (final l in doc.lessons) {
        expect(l.lesson, greaterThan(0));
      }
      expect(doc.missingLessons,
          (rawLessons['missingLessons'] as List).cast<int>());
      expect(doc.lessonByNumber(doc.lessons.first.lesson),
          same(doc.lessons.first));
      expect(doc.lessonByNumber(-1), isNull);
    });

    test('every word has the id, kana and gloss each parser reads', () {
      for (final w in doc.words) {
        expect(w.id, isNotEmpty);
        expect(w.kana, isNotEmpty, reason: w.id);
        expect(w.gloss, isNotEmpty, reason: w.id);
      }
    });

    test('the optional word fields match the raw file, word by word', () {
      final raw = [
        for (final l in rawLessons['lessons'] as List)
          for (final i in (l as Map)['items'] as List) i as Map<String, dynamic>
      ];
      final words = doc.words.toList();
      expect(words.length, raw.length);
      for (var n = 0; n < raw.length; n++) {
        final r = raw[n];
        final w = words[n];
        expect(w.id, r['id']);
        expect(w.image, r['image']);
        expect(w.kanji, (r['kanji'] as List? ?? const []).cast<String>());
        expect(w.speech, (r['speech'] as List? ?? const []).cast<String>());
        expect(w.context, r['context']);
        expect(w.verbGroup, r['verbGroup']);
        expect(w.groupUncertain, r['groupUncertain']);
        expect(w.isGroupUncertain, r['groupUncertain'] == true);
        expect(w.intransitive, r['intransitive']);
        expect(w.dictionary, r['dictionary']);
        expect(w.teForm, r['teForm']);
        expect(w.toJson(), r, reason: 'the map view Task 7 hands to old code');
      }
      // The optional fields are not all absent: each parser has data to read.
      expect(words.where((w) => w.image != null), isNotEmpty);
      expect(words.where((w) => w.image == null), isNotEmpty);
      expect(words.where((w) => w.kanji.isNotEmpty), isNotEmpty);
      expect(words.where((w) => w.speech.isNotEmpty), isNotEmpty);
      expect(words.where((w) => w.verbGroup != null), isNotEmpty);
      expect(words.where((w) => w.context != null), isNotEmpty);
    });

    test(
        'a word id is its picture stem, else its own id, as the item catalog keys it',
        () {
      for (final w in doc.words) {
        final image = w.image;
        if (image == null || image.isEmpty) {
          expect(w.itemId, w.id);
        } else {
          expect(image, endsWith('/${w.itemId}.webp'));
          expect(image.split('/').last, wordPicture(w.itemId));
        }
      }
    });

    test('no word field in the file is left untyped', () {
      const typed = {
        'id',
        'kana',
        'gloss',
        'image',
        'kanji',
        'speech',
        'context',
        'verbGroup',
        'groupUncertain',
        'intransitive',
        'dictionary',
        'teForm',
      };
      for (final l in rawLessons['lessons'] as List) {
        for (final i in (l as Map)['items'] as List) {
          expect(typed, containsAll((i as Map).keys), reason: '${i['id']}');
        }
      }
    });
  });

  group('jp_grammar.json', () {
    late JpGrammarDoc doc;
    setUp(() async => doc = await LessonCatalog.grammar());

    test('has grammar lessons and points, counted against the raw file', () {
      final rawList = rawGrammar['grammar'] as List;
      expect(doc.lessons, isNotEmpty);
      expect(doc.lessons.length, rawList.length);
      final points = [for (final l in doc.lessons) ...l.points];
      expect(points, isNotEmpty);
      expect(
          points.length,
          rawList.fold<int>(
              0, (n, l) => n + ((l as Map)['points'] as List).length));
      expect(doc.raw, rawGrammar, reason: 'the decoded map old callers read');
    });

    test('the grammar point fields the item catalog reads', () {
      for (final l in doc.lessons) {
        expect(l.lesson, greaterThan(0));
        for (final p in l.points) {
          expect(p.id, isNotEmpty);
          expect(p.pattern, isNotEmpty, reason: p.id);
          for (final q in p.practice) {
            expect(q.kind, isNotEmpty, reason: p.id);
            expect(q.prompt, isNotEmpty, reason: p.id);
            expect(q.answer, isNotEmpty, reason: p.id);
          }
          for (final e in p.examples) {
            expect(e.jp, isNotEmpty, reason: p.id);
          }
        }
      }
      final points = [for (final l in doc.lessons) ...l.points];
      expect(points.where((p) => p.practice.isNotEmpty), isNotEmpty);
      expect(points.where((p) => p.examples.isNotEmpty), isNotEmpty);
      expect(points.where((p) => p.prereqs.isNotEmpty), isNotEmpty);
    });

    test('the practice fields the study kit answer matcher reads', () {
      final raw = [
        for (final l in rawGrammar['grammar'] as List)
          for (final p in (l as Map)['points'] as List)
            for (final q in ((p as Map)['practice'] as List? ?? const []))
              q as Map<String, dynamic>
      ];
      final typed = [
        for (final l in doc.lessons)
          for (final p in l.points) ...p.practice
      ];
      expect(typed.length, raw.length);
      for (var n = 0; n < raw.length; n++) {
        final r = raw[n];
        final q = typed[n];
        expect(q.answer, r['answer']);
        expect(q.accepted, (r['accepted'] as List? ?? const []).cast<String>());
        expect(q.answerRuby, r['answer_ruby']);
        expect(q.acceptedRuby,
            (r['accepted_ruby'] as List? ?? const []).cast<String>());
        expect(q.raw, r);
      }
    });

    test('the speech-only kanji forms the speech judge reads', () {
      final example = doc.lessons.first.points.first.examples.first;
      expect(example.speechForms, ['頭が 痛いんです。']);
      final fill = doc.lessons.first.points.first.practice.first;
      expect(fill.speechForms, ['犬が 好きなんです。']);
    });

    test('the particle fields the item catalog reads', () {
      expect(doc.particles, isNotEmpty);
      for (final p in doc.particles) {
        expect(p.id, isNotEmpty);
        expect(p.expression, isNotEmpty, reason: p.id);
        final cloze = p.cloze;
        if (cloze != null) {
          expect(cloze.prompt, isNotEmpty, reason: p.id);
          expect(cloze.answer, isNotEmpty, reason: p.id);
        }
      }
      expect(doc.particles.where((p) => p.cloze != null), isNotEmpty);
      expect(doc.particles.where((p) => p.taughtIn.isNotEmpty), isNotEmpty);
      expect(doc.particles.where((p) => p.sentences.length > 1), isNotEmpty);
    });

    test('the pair rows match their verb_pair catalog rows', () {
      expect(doc.pairs, isNotEmpty);
      final rows = [
        for (final c in doc.catalog)
          if (c.type == 'verb_pair') c
      ];
      expect(rows.length, doc.pairs.length);
      for (var i = 0; i < rows.length; i++) {
        final p = doc.pairs[i];
        expect(p.intransitive, isNotEmpty);
        expect(p.transitive, isNotEmpty);
        expect(rows[i].title, '${p.intransitive} / ${p.transitive}');
        expect(rows[i].id, isNotEmpty);
      }
    });

    test('the reference table fields the item catalog reads', () {
      expect(doc.reference, isNotEmpty);
      for (final t in doc.reference) {
        expect(t.id, isNotEmpty);
        expect(t.title, isNotEmpty, reason: t.id);
        expect(t.rows, isNotEmpty, reason: t.id);
        expect(t.cells, isNotEmpty, reason: t.id);
        for (final c in t.cells) {
          expect(t.rows, contains(c.row), reason: t.id);
          expect(c.col, isNotEmpty, reason: t.id);
          expect(c.reading, isNotEmpty, reason: t.id);
          expect(c.mark, isNotEmpty, reason: t.id);
        }
      }
    });

    test('the conjugation fields the item catalog reads', () {
      final c = doc.conjugation;
      expect(c.forms, isNotEmpty);
      expect(c.verbs, isNotEmpty);
      for (final v in c.verbs) {
        expect(v.dictionary, isNotEmpty);
        expect(const [1, 2, 3], contains(v.group), reason: v.dictionary);
      }
      final rawVerbs = ((rawGrammar['conjugation'] as Map)['verbs'] as List)
          .cast<Map<String, dynamic>>();
      for (var i = 0; i < rawVerbs.length; i++) {
        for (final form in c.forms) {
          expect(c.verbs[i].form(form), rawVerbs[i][form] as String? ?? '');
        }
      }
    });
  });

  group('the course comes from the signed-in account', () {
    test('the first load downloads both files from the account', () async {
      final lessons = await LessonCatalog.lessons();
      final grammar = await LessonCatalog.grammar();
      expect(lessons.course, rawLessons['course']);
      expect(grammar.raw, rawGrammar);
      expect(alice.downloads.take(2), [kCourseLessonsFile, kCourseGrammarFile]);
      expect(alice.manifestReads, 1, reason: 'one sync per app run');
    });

    test('a later run opens the course offline from the cache', () async {
      await LessonCatalog.lessons();
      await source.prefetched;

      // The next app run, with no network.
      alice.online = false;
      alice.downloads.clear();
      final offline = _run(accounts, caches, () => 'alice');
      LessonCatalog.useSourceForTest(offline);

      final lessons = await LessonCatalog.lessons();
      final grammar = await LessonCatalog.grammar();
      expect(lessons.words.length, rawLessons['itemCount']);
      expect(grammar.lessons, isNotEmpty);
      for (final file in _pictureFiles) {
        expect(await offline.pictureBytes(file), _png, reason: file);
      }
      expect(alice.downloads, isEmpty);
    });

    test('a manifest read that hangs falls back to the cached copy', () async {
      await LessonCatalog.lessons();
      alice.hang = true;
      final slow = _run(accounts, caches, () => 'alice',
          timeout: const Duration(milliseconds: 10));
      LessonCatalog.useSourceForTest(slow);
      expect((await LessonCatalog.lessons()).course, rawLessons['course']);
    });

    test('offline before the first load, the catalog says so and retries later',
        () async {
      alice.online = false;
      await expectLater(
          LessonCatalog.lessons(), throwsA(isA<CourseUnavailable>()));
      alice.online = true;
      expect((await LessonCatalog.lessons()).course, rawLessons['course']);
    });

    test('an account with no course gives CourseUnavailable', () async {
      alice.files.clear();
      alice.fileHashes.clear();
      alice.pictureHashes.clear();
      await expectLater(
          LessonCatalog.grammar(), throwsA(isA<CourseUnavailable>()));
    });

    test('signed out, nothing loads and nothing downloads', () async {
      LessonCatalog.useSourceForTest(_run(accounts, caches, () => null));
      await expectLater(
          LessonCatalog.lessons(), throwsA(isA<CourseUnavailable>()));
      expect(alice.manifestReads, 0);
      expect(alice.downloads, isEmpty);
    });

    test('a new publish downloads only the file whose hash changed', () async {
      await LessonCatalog.lessons();
      await source.prefetched;

      final changed = Map<String, dynamic>.of(rawGrammar)
        ..['note'] = 'published again';
      alice.put(kCourseGrammarFile,
          Uint8List.fromList(utf8.encode(json.encode(changed))), 'grammar-v2');
      alice.downloads.clear();

      LessonCatalog.useSourceForTest(_run(accounts, caches, () => 'alice'));
      expect((await LessonCatalog.grammar()).raw['note'], 'published again');
      await LessonCatalog.lessons();
      expect(alice.downloads, [kCourseGrammarFile]);
    });

    test('pictures are fetched once into a cache that keeps them', () async {
      await LessonCatalog.lessons();
      await source.prefetched;
      expect(alice.downloads.where((p) => p.startsWith('img/')).toSet(),
          {for (final f in _pictureFiles) 'img/$f'});
      final cache = caches['alice']! as MemoryCourseCache;
      for (final f in _pictureFiles) {
        expect(cache.files['img/$f'], _png, reason: f);
      }
    });

    test('the web cache fetches a picture only when it is shown', () async {
      caches['alice'] = MemoryCourseCache();
      final web = _run(accounts, caches, () => 'alice');
      LessonCatalog.useSourceForTest(web);
      await LessonCatalog.lessons();
      await web.prefetched;
      expect(alice.downloads.where((p) => p.startsWith('img/')), isEmpty);

      final file = _pictureFiles.first;
      expect(await web.pictureBytes(file), _png);
      expect(await web.pictureBytes(file), _png);
      expect(alice.downloads.where((p) => p.startsWith('img/')), ['img/$file']);
    });

    test('parses each file once and caches it', () async {
      final a = await LessonCatalog.lessons();
      final b = await LessonCatalog.lessons();
      expect(identical(a, b), isTrue);
      final g = await LessonCatalog.grammar();
      final h = await LessonCatalog.grammar();
      expect(identical(g, h), isTrue);
    });

    test("a second account never sees the first account's course", () async {
      var uid = 'alice';
      final bob = _FakeAccount('bob');
      final bobs = Map<String, dynamic>.of(rawLessons)..['course'] = "Bob's";
      bob.put(kCourseLessonsFile,
          Uint8List.fromList(utf8.encode(json.encode(bobs))), 'bob-v1');
      accounts['bob'] = bob;
      caches['bob'] = MemoryCourseCache(keepsOffline: true);
      LessonCatalog.useSourceForTest(_run(accounts, caches, () => uid));

      expect((await LessonCatalog.lessons()).course, rawLessons['course']);
      uid = 'bob';
      expect((await LessonCatalog.lessons()).course, "Bob's");
      expect(coursePicture('L02_00.webp'),
          isNot(equals(CoursePicture(source, 'L02_00.webp', 'alice'))));
    });

    // ItemCatalog.load and JpGrammarData.load sit on top of LessonCatalog. Each expected
    // catalog below is built by ItemCatalog.fromDocs from the raw fixture files, which
    // never touches the load cache.
    List<String> idsOf(ItemCatalog c) => [for (final i in c.items) i.id];
    final expectedIds = idsOf(ItemCatalog.fromDocs(rawGrammar, rawLessons));

    /// Bob's course: the made-up course without the word L02_00 and without its last
    /// particle.
    ({Map<String, dynamic> grammar, Map<String, dynamic> lessons}) addBob() {
      final lessons =
          json.decode(json.encode(rawLessons)) as Map<String, dynamic>;
      ((lessons['lessons'] as List).first['items'] as List)
          .removeWhere((w) => (w as Map)['id'] == 'L02_00');
      final grammar =
          json.decode(json.encode(rawGrammar)) as Map<String, dynamic>;
      (grammar['particles'] as List).removeLast();
      final bob = _FakeAccount('bob')
        ..put(kCourseLessonsFile,
            Uint8List.fromList(utf8.encode(json.encode(lessons))), 'bob-l1')
        ..put(kCourseGrammarFile,
            Uint8List.fromList(utf8.encode(json.encode(grammar))), 'bob-g1');
      accounts['bob'] = bob;
      caches['bob'] = MemoryCourseCache(keepsOffline: true);
      return (grammar: grammar, lessons: lessons);
    }

    test('the item catalog loads again after an offline first load', () async {
      alice.online = false;
      await expectLater(ItemCatalog.load(), throwsA(isA<CourseUnavailable>()));
      await expectLater(
          JpGrammarData.load(), throwsA(isA<CourseUnavailable>()));
      alice.online = true;
      expect(idsOf(await ItemCatalog.load()), expectedIds);
      expect(
          (await JpGrammarData.load())['particles'], rawGrammar['particles']);
    });

    test('the item catalog loads after a signed-out first load', () async {
      String? uid;
      LessonCatalog.useSourceForTest(_run(accounts, caches, () => uid));
      await expectLater(ItemCatalog.load(), throwsA(isA<CourseUnavailable>()));
      await expectLater(
          JpGrammarData.load(), throwsA(isA<CourseUnavailable>()));
      uid = 'alice';
      expect(idsOf(await ItemCatalog.load()), expectedIds);
      expect(
          (await JpGrammarData.load())['particles'], rawGrammar['particles']);
    });

    test('the item catalog loads after an account gets its first course',
        () async {
      final files = Map.of(alice.files);
      final fileHashes = Map.of(alice.fileHashes);
      alice.files.clear();
      alice.fileHashes.clear();
      await expectLater(ItemCatalog.load(), throwsA(isA<CourseUnavailable>()));
      alice.files.addAll(files);
      alice.fileHashes.addAll(fileHashes);
      LessonCatalog.useSourceForTest(_run(accounts, caches, () => 'alice'));
      expect(idsOf(await ItemCatalog.load()), expectedIds);
    });

    test('one course builds one item catalog', () async {
      final a = await ItemCatalog.load();
      final b = await ItemCatalog.load();
      expect(identical(a, b), isTrue);
      expect(identical(await JpGrammarData.load(), await JpGrammarData.load()),
          isTrue);
    });

    test(
        "a second account gets its own item catalog, and the first gets its "
        'own back', () async {
      var uid = 'alice';
      final bobs = addBob();
      final bobIds = idsOf(ItemCatalog.fromDocs(bobs.grammar, bobs.lessons));
      expect(bobIds, isNot(expectedIds));
      LessonCatalog.useSourceForTest(_run(accounts, caches, () => uid));

      expect(idsOf(await ItemCatalog.load()), expectedIds);
      expect(
          (await JpGrammarData.load())['particles'], rawGrammar['particles']);
      uid = 'bob';
      final forBob = await ItemCatalog.load();
      expect(idsOf(forBob), bobIds);
      expect(forBob.byId('L02_00'), isNull);
      expect(
          (await JpGrammarData.load())['particles'], bobs.grammar['particles']);
      uid = 'alice';
      final forAlice = await ItemCatalog.load();
      expect(idsOf(forAlice), expectedIds);
      expect(forAlice.byId('L02_00'), isNotNull);
    });

    test('an account switch during the load never mixes two courses', () async {
      final bobs = addBob();
      final bobIds = idsOf(ItemCatalog.fromDocs(bobs.grammar, bobs.lessons));
      final gate = Completer<void>();
      final switching = _GatedSource({
        'alice': {
          kCourseGrammarFile: json.encode(rawGrammar),
          kCourseLessonsFile: json.encode(rawLessons),
        },
        'bob': {
          kCourseGrammarFile: json.encode(bobs.grammar),
          kCourseLessonsFile: json.encode(bobs.lessons),
        },
      }, holdGrammarOf: 'alice', gate: gate.future);
      LessonCatalog.useSourceForTest(switching);

      final loading = ItemCatalog.load();
      switching.uid = 'bob';
      gate.complete();
      expect(idsOf(await loading), bobIds);
    });

    // The upload lands after the grammar read (between the load's two reads) or after
    // the words read (the load holds both old files). Each expected catalog comes from
    // ItemCatalog.fromDocs over the second upload's raw files.
    for (final held in [kCourseGrammarFile, kCourseLessonsFile]) {
      test('a course upload after the $held read never mixes two uploads',
          () async {
        final second = addBob();
        final secondIds =
            idsOf(ItemCatalog.fromDocs(second.grammar, second.lessons));
        expect(secondIds, isNot(expectedIds));
        final uploading = _UploadingSource(
            {
              kCourseGrammarFile: json.encode(rawGrammar),
              kCourseLessonsFile: json.encode(rawLessons),
            },
            uploadAfterReading: held,
            next: {
              kCourseGrammarFile: json.encode(second.grammar),
              kCourseLessonsFile: json.encode(second.lessons),
            });
        addTearDown(uploading.close);
        LessonCatalog.useSourceForTest(uploading);
        final before = LessonCatalog.changes.value;

        final loaded = await ItemCatalog.load();
        expect(LessonCatalog.changes.value, before + 1);
        expect(idsOf(loaded), secondIds);
        expect(loaded.byId('L02_00'), isNull);
        expect(identical(await ItemCatalog.load(), loaded), isTrue);
      });
    }

    test('a words-file picture path shows the account picture by file name',
        () {
      expect(coursePicture('course/img/L02_00.webp'),
          CoursePicture(source, 'L02_00.webp', 'alice'));
      expect(coursePicture(wordPicture('L02_00')),
          CoursePicture(source, 'L02_00.webp', 'alice'));
    });

    testWidgets('a course picture renders from the cache with no network',
        (tester) async {
      await tester.runAsync(() async {
        await LessonCatalog.lessons();
        await source.prefetched;
      });
      alice.online = false;
      final offline = _run(accounts, caches, () => 'alice');
      LessonCatalog.useSourceForTest(offline);
      final image = coursePicture(wordPicture('L02_00'));

      Object? failed;
      await tester.runAsync(() async {
        final done = Completer<void>();
        image.resolve(ImageConfiguration.empty).addListener(ImageStreamListener(
            (_, __) => done.complete(),
            onError: (e, _) => done.completeError(e)));
        await done.future.catchError((Object e) => failed = e);
      });
      expect(failed, isNull);
    });

    test('item ids stay the same: a word id is its picture stem', () async {
      final catalog = ItemCatalog.fromDocs(rawGrammar, rawLessons);
      final words = (await LessonCatalog.lessons()).words.toList();
      expect([for (final i in catalog.ofKind(ItemKind.word)) i.id],
          [for (final w in words) w.itemId]);
      expect(words.map((w) => w.itemId), contains('L02_00'));
      // A word with no picture keeps its own id.
      expect(words.map((w) => w.itemId), contains('w.ochiru'));
    });
  });

  test('a malformed file throws a FormatException naming the field', () {
    expect(
        () => JpLessonsDoc.fromJson({
              'course': 'x',
              'lessons': [
                {
                  'lesson': 2,
                  'items': [
                    {'kana': 'ほん', 'gloss': 'book'}
                  ]
                }
              ]
            }),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('id'))));
  });
}
