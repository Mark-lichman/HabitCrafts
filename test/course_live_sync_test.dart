// Tests for live course sync (plan 2026-12-09-starter-tree, Task 1, End state 3, PIN-3).
//
// One account is open on the phone (a cache that keeps the course offline) and on the web (a
// memory cache). The fake account's manifest watch stands in for the Firestore snapshot
// listener on `users/{uid}/jp_course/manifest`. The cases: a new upload whose hashes differ
// drops the sync and the parsed files, bumps `LessonCatalog.changes`, and the next read
// loads the new course, on both caches; a manifest with the same hashes, a null manifest, a
// watch error and an offline account change nothing and keep the cached copy; a manifest
// of an account no longer signed in is ignored; and the Library card and the item page
// reload on the change with no restart.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/backend/backend.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

const _dir = 'test/fixtures/course';

Uint8List _bytes(String name) => File('$_dir/$name').readAsBytesSync();

/// The made-up words file with its course name and the first word's kana changed: a second
/// upload of the course.
Uint8List _secondUpload() {
  final doc = json.decode(utf8.decode(_bytes(kCourseLessonsFile)))
      as Map<String, dynamic>;
  doc['course'] = 'Second upload course';
  final first = ((doc['lessons'] as List).first as Map)['items'] as List;
  (first.first as Map)['kana'] = 'こねこ';
  return Uint8List.fromList(utf8.encode(json.encode(doc)));
}

/// One account's course with a manifest watch the test drives.
class _LiveAccount implements CourseRemote {
  _LiveAccount() {
    files[kCourseLessonsFile] = _bytes(kCourseLessonsFile);
    files[kCourseGrammarFile] = _bytes(kCourseGrammarFile);
    hashes[kCourseLessonsFile] = 'lessons-v1';
    hashes[kCourseGrammarFile] = 'grammar-v1';
  }

  final Map<String, Uint8List> files = {};
  final Map<String, String> hashes = {};
  final List<String> downloads = [];
  bool online = true;

  /// The snapshot listener: each event is one manifest the server sent.
  final StreamController<CourseManifest?> watch =
      StreamController<CourseManifest?>.broadcast();
  int watches = 0;

  CourseManifest now() => CourseManifest.fromJson({
        'files': {...hashes},
        'pictures': const <String, String>{},
      });

  /// publish.py writing a new words file, then the manifest last.
  void upload(Uint8List lessons, String hash) {
    files[kCourseLessonsFile] = lessons;
    hashes[kCourseLessonsFile] = hash;
    watch.add(now());
  }

  @override
  Future<CourseManifest?> manifest() async {
    if (!online) throw const SocketException('offline');
    return now();
  }

  @override
  Stream<CourseManifest?> manifests() {
    watches++;
    return watch.stream;
  }

  @override
  Future<Uint8List> download(String path) async {
    if (!online) throw const SocketException('offline');
    downloads.add(path);
    return files[path]!;
  }
}

AccountCourseSource _device(_LiveAccount account, CourseCache cache,
        {String? Function()? uid}) =>
    AccountCourseSource(
      uid: uid ?? () => 'alice',
      remote: (_) => account,
      cache: (_) async => cache,
    );

Future<void> _drain() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _LiveAccount account;

  // The screens' Google fonts never reach the network in a test.
  setUpAll(holdHttpRequests);
  setUp(() => account = _LiveAccount());
  tearDown(() => account.watch.close());
  tearDownAll(
      () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));

  for (final phone in [true, false]) {
    final device = phone ? 'phone' : 'web';

    test('$device: a new upload reloads the course on the next read', () async {
      LessonCatalog.useSourceForTest(
          _device(account, MemoryCourseCache(keepsOffline: phone)));
      final before = LessonCatalog.changes.value;
      final first = await LessonCatalog.lessons();
      expect(first.course, 'Made-up test course');
      expect(account.watches, 1, reason: 'the first read starts the watch');

      // The listener's first snapshot is the manifest just loaded: nothing changes.
      account.watch.add(account.now());
      await _drain();
      expect(LessonCatalog.changes.value, before);
      expect(identical(await LessonCatalog.lessons(), first), isTrue);

      account.downloads.clear();
      account.upload(_secondUpload(), 'lessons-v2');
      await _drain();
      expect(LessonCatalog.changes.value, before + 1);

      final second = await LessonCatalog.lessons();
      expect(second.course, 'Second upload course');
      expect(second.lessons.first.items.first.kana, 'こねこ');
      expect(account.downloads, [kCourseLessonsFile],
          reason: 'only the changed file downloads again');
      expect(account.watches, 1, reason: 'the same watch stays open');
    });

    test(
        '$device: offline, a null manifest or a watch error keeps the cached copy',
        () async {
      LessonCatalog.useSourceForTest(
          _device(account, MemoryCourseCache(keepsOffline: phone)));
      final before = LessonCatalog.changes.value;
      final first = await LessonCatalog.lessons();

      account.online = false;
      account.watch.add(null);
      await _drain();
      account.watch.addError(const SocketException('offline'));
      await _drain();

      expect(LessonCatalog.changes.value, before);
      final again = await LessonCatalog.lessons();
      expect(identical(again, first), isTrue);
      expect(again.course, 'Made-up test course');
    });
  }

  test('a watch that ended in an error starts again with the next load',
      () async {
    // The web, offline before its first load: the load fails and the watch is refused.
    LessonCatalog.useSourceForTest(_device(account, MemoryCourseCache()));
    account.online = false;
    await expectLater(
        LessonCatalog.lessons(), throwsA(isA<CourseUnavailable>()));
    account.watch.addError(const SocketException('offline'));
    await _drain();
    expect(account.watches, 1);

    // Back online, the next read loads again and watches again.
    account.online = true;
    expect((await LessonCatalog.lessons()).course, 'Made-up test course');
    expect(account.watches, 2);

    // A refused watch is not reopened by each read of a loaded course.
    account.watch.addError(const SocketException('refused'));
    await _drain();
    await LessonCatalog.lessons();
    await LessonCatalog.grammar();
    expect(account.watches, 2, reason: 'no new watch per read');
  });

  test('a manifest of an account no longer signed in changes nothing',
      () async {
    String? uid = 'alice';
    LessonCatalog.useSourceForTest(_device(
        account, MemoryCourseCache(keepsOffline: true),
        uid: () => uid));
    final before = LessonCatalog.changes.value;
    await LessonCatalog.lessons();

    uid = null;
    account.upload(_secondUpload(), 'lessons-v2');
    await _drain();
    expect(LessonCatalog.changes.value, before);
  });

  testWidgets('the Library card shows the new course with no restart',
      (tester) async {
    LessonCatalog.useSourceForTest(
        _device(account, MemoryCourseCache(keepsOffline: true)));
    await tester.pumpWidget(MaterialApp(
      home: QuietRoomLibraryWidget(
        lessons: Stream<List<LessonsRecord>>.value(const []),
        articles: Stream<List<ArticlesRecord>>.value(const []),
      ),
    ));
    await _settle(tester);
    expect(find.textContaining('Made-up test course · '), findsOneWidget);

    account.upload(_secondUpload(), 'lessons-v2');
    await _settle(tester);
    expect(find.textContaining('Second upload course · '), findsOneWidget);
    expect(find.textContaining('Made-up test course'), findsNothing);
  });

  testWidgets('the open item page shows the new course with no restart',
      (tester) async {
    LessonCatalog.useSourceForTest(
        _device(account, MemoryCourseCache(keepsOffline: true)));
    final word = (await tester.runAsync(ItemCatalog.load))!
        .ofKind(ItemKind.word)
        .firstWhere((w) => w.id == 'L02_00');
    final oldHeading = itemHeading(word);

    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: ItemDetailWidget(
        itemId: word.id,
        store: JpStoreMemory(),
        goals: const EmptyGoalSource(),
      ),
    ));
    await _settle(tester);
    expect(find.text(oldHeading), findsOneWidget);

    account.upload(_secondUpload(), 'lessons-v2');
    await _settle(tester);
    final renamed = (await tester.runAsync(ItemCatalog.load))!.byId(word.id)!;
    final newHeading = itemHeading(renamed);
    expect(newHeading, isNot(oldHeading),
        reason: 'the second upload renames the word');
    expect(find.text(newHeading), findsOneWidget);
    expect(find.text(oldHeading), findsNothing);
  });
}
