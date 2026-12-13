// Tests for an account's material (plan 2026-12-11-onboarding, Task 7, End state 3, D6, D7,
// #327).
//
// The material documents `users/{uid}/jp_materials/{id}` read and write their kind, sample id
// and time, and a kind a later build writes is skipped. With no course manifest, the course
// source joins the starter course and each chosen sample from `samples/jp/{sampleId}/` into
// one words file and one grammar file the catalog builds from. A sample's files and pictures
// come from the sample's folder and are cached by its manifest's hashes. An account with its
// own course keeps it unchanged, online and offline, and its materials are never read. With
// no course and no material, the learner reads "Pick a sample or the starter course to
// begin", never "connect once". A material added later reloads the course.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/materials.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart' show ReportCapture, pumpStudyScreen;

const _dir = 'test/fixtures/course';

Uint8List _bytes(String name) => File('$_dir/$name').readAsBytesSync();

Map<String, Object?> _decode(Uint8List bytes) =>
    (json.decode(utf8.decode(bytes)) as Map).cast<String, Object?>();

/// The account's own course: a manifest and the files it names, or none.
class _Account implements CourseRemote {
  _Account({this.hasCourse = false});

  bool hasCourse;
  bool online = true;
  final List<String> downloads = [];

  @override
  Future<CourseManifest?> manifest() async {
    if (!online) throw const SocketException('offline');
    return hasCourse
        ? CourseManifest.fromJson({
            'files': {kCourseLessonsFile: 'own-l', kCourseGrammarFile: 'own-g'},
          })
        : null;
  }

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    if (!online) throw const SocketException('offline');
    downloads.add(path);
    return _bytes(path);
  }
}

/// The account's material documents and the shared samples in Storage.
class _Materials implements MaterialsRemote {
  final List<CourseMaterial> list = [];

  /// Storage under `samples/jp/`, by path.
  final Map<String, Uint8List> storage = {};
  final List<String> downloads = [];
  int reads = 0;
  bool online = true;

  /// Puts the made-up course in Storage as the sample [id], with its own manifest.
  void publishSample(String id, {Map<String, String> pictures = const {}}) {
    storage['samples/jp/$id/$kCourseLessonsFile'] = _bytes(kCourseLessonsFile);
    storage['samples/jp/$id/$kCourseGrammarFile'] = _bytes(kCourseGrammarFile);
    for (final p in pictures.keys) {
      storage['samples/jp/$id/img/$p'] = Uint8List.fromList([1, 2, 3]);
    }
    storage['samples/jp/$id/$kSampleManifestFile'] =
        Uint8List.fromList(utf8.encode(json.encode({
      'files': {kCourseLessonsFile: '$id-l', kCourseGrammarFile: '$id-g'},
      'pictures': pictures,
    })));
  }

  @override
  Future<List<CourseMaterial>> materials() async {
    reads++;
    if (!online) throw const SocketException('offline');
    return [...list];
  }

  @override
  Future<void> add(CourseMaterial material) async {
    list.removeWhere((m) => m.id == material.id);
    list.add(material);
  }

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) async {
    if (!online) throw const SocketException('offline');
    final at = 'samples/jp/$sampleId/$path';
    downloads.add(at);
    final bytes = storage[at];
    if (bytes == null) throw StateError('no $at');
    return bytes;
  }
}

/// A starter course of two sounds, so a test reads no asset.
Future<String> _starter() async => json.encode({
      'course': 'Starter course',
      'lessons': [
        {
          'lesson': -2,
          'source': 'starter hira a',
          'items': [
            {'id': 'starter_hira_a', 'kana': 'あ', 'gloss': 'the sound a'},
            {'id': 'starter_hira_i', 'kana': 'い', 'gloss': 'the sound i'},
          ],
        },
      ],
    });

AccountCourseSource _source(_Account account, _Materials materials,
        {CourseCache? cache}) =>
    AccountCourseSource(
      uid: () => 'learner',
      remote: (_) => account,
      cache: (_) async => cache ?? MemoryCourseCache(),
      materials: (_) => materials,
      starterLessons: _starter,
    );

Future<JpLessonsDoc> _lessons(CourseSource source) async =>
    JpLessonsDoc.fromJson(_decode(Uint8List.fromList(
        utf8.encode(await source.readFile(kCourseLessonsFile)))));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixtureWords =
      JpLessonsDoc.fromJson(_decode(_bytes(kCourseLessonsFile)));
  final fixtureGrammar = _decode(_bytes(kCourseGrammarFile));

  tearDown(() => LessonCatalog.useSourceForTest(const FixtureCourseSource()));

  group('the material document', () {
    test('a starter and a sample keep a fixed id, and write only set fields',
        () {
      final at = DateTime.utc(2026, 12, 11, 9);
      final starter = CourseMaterial.starter(addedAt: at);
      expect(starter.id, 'starter');
      expect(starter.toMap(), {'kind': 'starter', 'addedAt': at});
      final sample = CourseMaterial.sample('mari-l30');
      expect(sample.id, 'sample-mari-l30');
      expect(sample.toMap(), {'kind': 'sample', 'sampleId': 'mari-l30'});
      expect(CourseMaterial.fromMap(sample.id, sample.toMap()), sample);
      expect(CourseMaterial.fromMap(starter.id, starter.toMap()), starter);
    });

    test(
        'a kind a later build writes, or a sample id that is not a slug, '
        'is not loaded', () {
      expect(CourseMaterial.fromMap('x', const {'kind': 'video'}).kind, isNull);
      expect(CourseMaterial.fromMap('x', const {'kind': 'video'}).loadable,
          isFalse);
      expect(CourseMaterial.fromMap('s', const {'kind': 'sheet'}).loadable,
          isFalse);
      for (final bad in ['', '../x', 'A', 'a/b', '-a', 'a' * 65]) {
        expect(isSampleId(bad), isFalse, reason: bad);
        expect(
            CourseMaterial.fromMap('s', {'kind': 'sample', 'sampleId': bad})
                .loadable,
            isFalse,
            reason: bad);
      }
      expect(isSampleId('mari-l30_2'), isTrue);
      expect(CourseMaterial.fromMap('s', const {'kind': 'sample'}).loadable,
          isFalse,
          reason: 'a sample with no id');
    });
  });

  group('composeCourse', () {
    // The lesson_catalog.dart and course_source.dart headers say the starter course is in
    // the repo and the app bundle. This reads the disk and pubspec.yaml, not the bundle.
    test('the starter course is a file in the repo that pubspec.yaml bundles',
        () {
      expect(File(kStarterCourseAsset).existsSync(), isTrue,
          reason: '$kStarterCourseAsset is not in the repo');
      final folder = kStarterCourseAsset.substring(
          0, kStarterCourseAsset.lastIndexOf('/'));
      final listed = File('pubspec.yaml')
          .readAsLinesSync()
          .map((l) => l.trim())
          .where((l) => l.startsWith('- '))
          .map((l) => l.substring(2).trim());
      expect(listed, contains('$folder/'),
          reason: 'pubspec.yaml does not bundle $folder/');
    });

    test('the starter course alone builds a catalog of its words', () async {
      final joined = composeCourse(
          starterLessons: _decode(
              Uint8List.fromList(utf8.encode(await loadStarterLessons()))));
      final catalog = ItemCatalog.fromDocs(
          json.decode(joined.grammar) as Map<String, dynamic>,
          json.decode(joined.lessons) as Map<String, dynamic>);
      expect(catalog.items, isNotEmpty);
      expect(catalog.items.every((i) => i.kind == ItemKind.word), isTrue);
      expect(catalog.byId('starter_hira_a')!.title, 'あ');
    });

    test('the starter course comes first, then each sample, each item once',
        () async {
      final sample = SampleCourse(
          id: 'one',
          lessons: _decode(_bytes(kCourseLessonsFile)),
          grammar: fixtureGrammar);
      final again = SampleCourse(
          id: 'two',
          lessons: _decode(_bytes(kCourseLessonsFile)),
          grammar: _decode(_bytes(kCourseGrammarFile)));
      final joined = composeCourse(
          starterLessons:
              _decode(Uint8List.fromList(utf8.encode(await _starter()))),
          samples: [sample, again]);
      final lessons = json.decode(joined.lessons) as Map<String, dynamic>;
      final grammar = json.decode(joined.grammar) as Map<String, dynamic>;
      final doc = JpLessonsDoc.fromJson(lessons);
      expect(doc.lessons.first.lesson, -2);
      expect(doc.words.length, 2 + fixtureWords.words.length,
          reason: 'the second copy of the sample adds no word');
      expect(doc.itemCount, doc.words.length);

      // The catalog builds: no item id twice, and every pair keeps its library row.
      final catalog = ItemCatalog.fromDocs(grammar, lessons);
      final alone = ItemCatalog.fromDocs(fixtureGrammar.cast<String, dynamic>(),
          _decode(_bytes(kCourseLessonsFile)).cast<String, dynamic>());
      expect(catalog.items.length, alone.items.length + 2);
      expect((grammar['pairs'] as List).length,
          (fixtureGrammar['pairs'] as List).length);
      for (final key in ['uses', 'words', 'particles', 'reference']) {
        expect(
            (grammar[key] as List).length, (fixtureGrammar[key] as List).length,
            reason: '$key joins each entry once');
      }
    });

    test(
        'two samples that share a lesson number join into one lesson, '
        'the later items after the earlier ones', () {
      SampleCourse sample(
              String id, List<String> words, String point, List<int> missing) =>
          SampleCourse(id: id, lessons: {
            'course': id,
            'missingLessons': missing,
            'lessons': [
              {
                'lesson': 1,
                'source': '$id sheet 1',
                'items': [
                  for (final w in words) {'id': w, 'kana': w, 'gloss': w},
                ],
              },
            ],
          }, grammar: {
            'grammar': [
              {
                'lesson': 1,
                'title': '$id grammar',
                'points': [
                  {'id': point, 'title': point},
                ],
              },
            ],
          });

      final joined = composeCourse(samples: [
        sample('one', ['w_a', 'w_shared'], 'p_one', [2, 3]),
        sample('two', ['w_shared', 'w_b'], 'p_two', [1, 3, 3]),
      ]);
      final lessons = json.decode(joined.lessons) as Map<String, dynamic>;
      final doc = JpLessonsDoc.fromJson(lessons);
      expect(doc.missingLessons, [2, 3],
          reason: 'a number is listed once, and never when a sample has it');
      expect(doc.lessons.map((l) => l.lesson), [1],
          reason: 'lesson 1 is listed once');
      expect(lessons['lessonCount'], 1);
      expect(doc.lessonByNumber(1)!.items.map((w) => w.id),
          ['w_a', 'w_shared', 'w_b']);
      expect(doc.lessonByNumber(1)!.source, 'one sheet 1',
          reason: 'the first sample names the lesson');
      expect(doc.itemCount, 3);

      final grammar = json.decode(joined.grammar) as Map<String, dynamic>;
      final glessons = grammar['grammar'] as List;
      expect(glessons.length, 1, reason: 'grammar lesson 1 is listed once');
      expect(
          [for (final p in (glessons.single as Map)['points'] as List) p['id']],
          ['p_one', 'p_two']);
    });
  });

  group('the course source with no manifest', () {
    test('no material: the learner is told to pick one, never "connect once"',
        () async {
      final source = _source(_Account(), _Materials());
      await expectLater(
          source.readFile(kCourseLessonsFile),
          throwsA(isA<CourseNoMaterial>()
              .having((e) => e.message, 'message', kPickMaterialLine)
              .having((e) => e.message, 'message',
                  isNot(contains('connect once')))));
    });

    test('only a material this build cannot load reads as no material',
        () async {
      final materials = _Materials()
        ..list.addAll([
          CourseMaterial.fromMap('x', const {'kind': 'sheet'}),
          CourseMaterial.fromMap(
              'y', const {'kind': 'sample', 'sampleId': '../x'}),
        ]);
      await expectLater(
          _source(_Account(), materials).readFile(kCourseLessonsFile),
          throwsA(isA<CourseNoMaterial>()));
      expect(materials.downloads, isEmpty);
    });

    test('offline on the first load still says to connect once', () async {
      final account = _Account()..online = false;
      final materials = _Materials()..online = false;
      await expectLater(
          _source(account, materials).readFile(kCourseLessonsFile),
          throwsA(isA<CourseUnavailable>()
              .having((e) => e, 'kind', isNot(isA<CourseNoMaterial>()))
              .having((e) => e.message, 'message', contains('connect once'))));
    });

    test(
        'a chosen sample loads from samples/jp/{sampleId}/, beside the starter',
        () async {
      final account = _Account();
      final materials = _Materials()
        ..publishSample('mari-l30')
        ..list.addAll([
          CourseMaterial.starter(),
          CourseMaterial.sample('mari-l30'),
        ]);
      final source = _source(account, materials);
      LessonCatalog.useSourceForTest(source);
      final catalog = await ItemCatalog.load();
      expect(catalog.byId('starter_hira_a'), isNotNull);
      expect(catalog.byId(fixtureWords.words.first.itemId), isNotNull);
      expect(
          materials.downloads,
          containsAll([
            'samples/jp/mari-l30/$kSampleManifestFile',
            'samples/jp/mari-l30/$kCourseLessonsFile',
            'samples/jp/mari-l30/$kCourseGrammarFile',
          ]));
      expect(account.downloads, isEmpty,
          reason: 'nothing is read under the account course folder');
    });

    test('a sample alone loads with no starter course', () async {
      final materials = _Materials()
        ..publishSample('mari-l30')
        ..list.add(CourseMaterial.sample('mari-l30'));
      final doc = await _lessons(_source(_Account(), materials));
      expect(doc.words.any((w) => w.id.startsWith('starter_')), isFalse);
      expect(doc.words.length, fixtureWords.words.length);
    });

    test('a sample unchanged since the last load is not downloaded again',
        () async {
      final cache = MemoryCourseCache(keepsOffline: true);
      final materials = _Materials()
        ..publishSample('mari-l30')
        ..list.add(CourseMaterial.sample('mari-l30'));
      await _lessons(_source(_Account(), materials, cache: cache));
      materials.downloads.clear();
      await _lessons(_source(_Account(), materials, cache: cache));
      expect(materials.downloads, ['samples/jp/mari-l30/$kSampleManifestFile']);
    });

    test('a sample that does not load is left out, and the rest still opens',
        () async {
      final materials = _Materials()
        ..list.addAll([
          CourseMaterial.starter(),
          CourseMaterial.sample('gone'),
        ]);
      final capture = ReportCapture();
      final doc = await _lessons(_source(_Account(), materials));
      final reports = capture.stop();
      expect([for (final w in doc.words) w.id],
          ['starter_hira_a', 'starter_hira_i']);
      expect(reports.map((r) => r.context.toString()),
          [contains('course sample load')],
          reason: 'the sample that did not load is reported');
    });

    test("a sample's picture downloads from the sample's folder", () async {
      final materials = _Materials()
        ..publishSample('mari-l30', pictures: {'S_01.webp': 'pic-1'})
        ..list.add(CourseMaterial.sample('mari-l30'));
      final account = _Account();
      final source = _source(account, materials);
      await source.readFile(kCourseLessonsFile);
      expect(await source.pictureBytes('S_01.webp'), [1, 2, 3]);
      expect(
          materials.downloads, contains('samples/jp/mari-l30/img/S_01.webp'));
      expect(account.downloads, isEmpty);
    });

    test('offline after a load, the joined course opens from the cache',
        () async {
      final cache = MemoryCourseCache(keepsOffline: true);
      final account = _Account();
      final materials = _Materials()..list.add(CourseMaterial.starter());
      await _lessons(_source(account, materials, cache: cache));
      account.online = false;
      materials.online = false;
      final doc = await _lessons(_source(account, materials, cache: cache));
      expect(doc.words.first.id, 'starter_hira_a');
    });

    test('a material added later reloads the course', () async {
      final materials = _Materials()
        ..publishSample('mari-l30')
        ..list.add(CourseMaterial.starter());
      final source = _source(_Account(), materials);
      LessonCatalog.useSourceForTest(source);
      final before = LessonCatalog.changes.value;
      expect((await LessonCatalog.lessons()).words.length, 2);

      await materials.add(CourseMaterial.sample('mari-l30'));
      source.refresh();
      await pumpEventQueue();
      expect(LessonCatalog.changes.value, before + 1);
      expect((await LessonCatalog.lessons()).words.length,
          2 + fixtureWords.words.length);
    });
  });

  group('an account with its own course', () {
    test('keeps it unchanged, and its materials are never read', () async {
      final account = _Account(hasCourse: true);
      final materials = _Materials()
        ..publishSample('mari-l30')
        ..list.addAll(
            [CourseMaterial.starter(), CourseMaterial.sample('mari-l30')]);
      final source = _source(account, materials);
      expect(await source.readFile(kCourseLessonsFile),
          utf8.decode(_bytes(kCourseLessonsFile)));
      expect(await source.readFile(kCourseGrammarFile),
          utf8.decode(_bytes(kCourseGrammarFile)));
      expect(materials.reads, 0);
      expect(materials.downloads, isEmpty);
    });

    test('offline, the cached own course stands, and materials are not read',
        () async {
      final cache = MemoryCourseCache(keepsOffline: true);
      final account = _Account(hasCourse: true);
      final materials = _Materials()..list.add(CourseMaterial.starter());
      await _source(account, materials, cache: cache)
          .readFile(kCourseLessonsFile);
      account.online = false;
      final text = await _source(account, materials, cache: cache)
          .readFile(kCourseLessonsFile);
      expect(text, utf8.decode(_bytes(kCourseLessonsFile)));
      expect(materials.reads, 0);
    });

    test('a course uploaded after the starter course replaces it', () async {
      final cache = MemoryCourseCache(keepsOffline: true);
      final account = _Account();
      final materials = _Materials()..list.add(CourseMaterial.starter());
      expect(
          (await _lessons(_source(account, materials, cache: cache)))
              .words
              .first
              .id,
          'starter_hira_a');
      account.hasCourse = true;
      expect(
          await _source(account, materials, cache: cache)
              .readFile(kCourseLessonsFile),
          utf8.decode(_bytes(kCourseLessonsFile)));
      expect(account.downloads, contains(kCourseLessonsFile));
    });
  });

  group('the Today card', () {
    testWidgets('with no course and no material, it says to pick one',
        (tester) async {
      await pumpStudyScreen(
          tester,
          const Scaffold(
              body: TonightCard(launch: null, error: CourseNoMaterial())));
      expect(find.text(kPickMaterialLine), findsOneWidget);
      expect(find.textContaining('connect once'), findsNothing);
      expect(find.text(kTonightCourseUnavailable), findsNothing);
    });

    test('extra practice says the same', () {
      expect(
          extraPracticeErrorLine(const CourseNoMaterial()), kPickMaterialLine);
      expect(extraPracticeErrorLine(const CourseUnavailable('offline')),
          kExtraPracticeCourseUnavailable);
    });
  });
}
