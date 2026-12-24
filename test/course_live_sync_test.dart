// Tests for live course sync (plan 2026-12-09-starter-tree, Task 1, End state 3, PIN-3).
//
// One account is open on the phone (a cache that keeps the course offline) and on the web (a
// memory cache). The fake account's manifest watch stands in for the Firestore snapshot
// listener on `users/{uid}/jp_course/manifest`. The cases: a new upload whose hashes differ
// drops the sync and the parsed files, bumps `LessonCatalog.changes`, and the next read
// loads the new course, on both caches; a manifest with the same hashes, a null manifest, a
// watch error and an offline account change nothing and keep the cached copy; after an
// offline load, a manifest of the cached files keeps them and one of other files reloads; a
// manifest of an account no longer signed in is ignored; a refused watch reopens after a
// sign-out and sign-in, also when the catalog serves its parsed files; an account switch stops
// the old watch; a new upload stops the old sync's picture prefetch, and its downloads in
// flight write neither the cache nor the index; a new upload, or a newer manifest after an
// offline load, gives each picture a new image cache key; and the Library's Lessons list, the Sheets
// list widget and the item page reload on the change with no restart, and the item page shows
// an error when the upload drops its item.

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
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show debugSetSharedJpStore;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart'
    show StudiedKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied_toggle.dart'
    show StudiedSheetsList;
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart' show Lesson;
import 'package:shared_preferences/shared_preferences.dart';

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
  final Map<String, String> pictures = {};
  final List<String> downloads = [];
  bool online = true;

  /// While set, each picture download waits on it: a slow picture fetch.
  Completer<void>? pictureGate;

  /// The snapshot listener: each event is one manifest the server sent.
  final StreamController<CourseManifest?> watch =
      StreamController<CourseManifest?>.broadcast();
  int watches = 0;

  CourseManifest now() => CourseManifest.fromJson({
        'files': {...hashes},
        'pictures': {...pictures},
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
    final gate = pictureGate;
    if (path.startsWith('img/') && gate != null) await gate.future;
    return files[path]!;
  }
}

AccountCourseSource _device(_LiveAccount account, CourseCache cache,
        {String? Function()? uid, CourseRemote Function(String uid)? remote}) =>
    AccountCourseSource(
      uid: uid ?? () => 'alice',
      remote: remote ?? (_) => account,
      cache: (_) async => cache,
    );

/// A device cache that already holds the first upload's course files and index, as after a
/// load in an earlier app run.
MemoryCourseCache _cachedFirstUpload({required bool keepsOffline}) {
  final cache = MemoryCourseCache(keepsOffline: keepsOffline);
  cache.files[kCourseLessonsFile] = _bytes(kCourseLessonsFile);
  cache.files[kCourseGrammarFile] = _bytes(kCourseGrammarFile);
  cache.files['.index.json'] = Uint8List.fromList(utf8.encode(json.encode({
    kCourseLessonsFile: 'lessons-v1',
    kCourseGrammarFile: 'grammar-v1',
  })));
  return cache;
}

/// The made-up words file with the item [id] removed: an upload that drops an item.
Uint8List _withoutItem(String id) {
  final doc = json.decode(utf8.decode(_bytes(kCourseLessonsFile)))
      as Map<String, dynamic>;
  for (final lesson in doc['lessons'] as List) {
    ((lesson as Map)['items'] as List)
        .removeWhere((i) => (i as Map)['id'] == id);
  }
  return Uint8List.fromList(utf8.encode(json.encode(doc)));
}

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

    test('$device: loaded offline, a manifest of the cached files keeps them',
        () async {
      LessonCatalog.useSourceForTest(
          _device(account, _cachedFirstUpload(keepsOffline: phone)));
      account.online = false;
      final before = LessonCatalog.changes.value;
      final first = await LessonCatalog.lessons();
      expect(first.course, 'Made-up test course');

      account.online = true;
      account.watch.add(account.now());
      await _drain();
      expect(LessonCatalog.changes.value, before,
          reason: 'the cached files are the newest, so nothing reloads');
      expect(identical(await LessonCatalog.lessons(), first), isTrue);
      expect(account.downloads, isEmpty);
    });

    test('$device: loaded offline, a manifest of other files reloads',
        () async {
      LessonCatalog.useSourceForTest(
          _device(account, _cachedFirstUpload(keepsOffline: phone)));
      account.online = false;
      final before = LessonCatalog.changes.value;
      await LessonCatalog.lessons();

      account.online = true;
      account.upload(_secondUpload(), 'lessons-v2');
      await _drain();
      expect(LessonCatalog.changes.value, before + 1);
      expect((await LessonCatalog.lessons()).course, 'Second upload course');
    });
  }

  test('a watch refused at sign-out reopens when the same account signs in',
      () async {
    String? uid = 'alice';
    final source =
        _device(account, MemoryCourseCache(keepsOffline: true), uid: () => uid);
    LessonCatalog.useSourceForTest(source);
    await LessonCatalog.lessons();
    expect(account.watches, 1);

    // Firestore ends the listener with permission-denied once the account signs out.
    uid = null;
    account.watch.addError(const SocketException('permission-denied'));
    await _drain();

    // The catalog keeps its parsed files for the same owner, so the test reads the source
    // itself, as a shown picture does.
    uid = 'alice';
    await source.readFile(kCourseLessonsFile);
    expect(account.watches, 2, reason: 'the same account watches again');

    final before = LessonCatalog.changes.value;
    account.upload(_secondUpload(), 'lessons-v2');
    await _drain();
    expect(LessonCatalog.changes.value, before + 1);
  });

  test('a watch refused while signed in reopens after a sign-out and sign-in',
      () async {
    String? uid = 'alice';
    LessonCatalog.useSourceForTest(_device(
        account, MemoryCourseCache(keepsOffline: true),
        uid: () => uid));
    await LessonCatalog.lessons();
    account.watch.addError(const SocketException('refused'));
    await _drain();
    await LessonCatalog.lessons();
    expect(account.watches, 1, reason: 'no new watch per read');

    // A read while signed out stops the watch, and the next sign-in starts a new one.
    uid = null;
    await expectLater(
        LessonCatalog.lessons(), throwsA(isA<CourseUnavailable>()));
    uid = 'alice';
    await LessonCatalog.lessons();
    expect(account.watches, 2);
  });

  test('switching account stops the first account\'s watch', () async {
    final bob = _LiveAccount();
    addTearDown(bob.watch.close);
    String? uid = 'alice';
    LessonCatalog.useSourceForTest(_device(
        account, MemoryCourseCache(keepsOffline: true),
        uid: () => uid, remote: (u) => u == 'bob' ? bob : account));
    await LessonCatalog.lessons();
    expect(account.watch.hasListener, isTrue);

    uid = 'bob';
    await LessonCatalog.lessons();
    expect(account.watches + bob.watches, 2);
    expect(account.watch.hasListener, isFalse,
        reason: 'the watch of alice stops when bob reads');
    expect(bob.watch.hasListener, isTrue);

    final before = LessonCatalog.changes.value;
    account.upload(_secondUpload(), 'lessons-v2');
    await _drain();
    expect(LessonCatalog.changes.value, before);
  });

  test('a new upload stops the old sync\'s picture prefetch', () async {
    for (var i = 0; i < 8; i++) {
      final name = 'P$i.webp';
      account.pictures[name] = 'pic-v1';
      account.files['img/$name'] = Uint8List.fromList([i]);
    }
    final gate = account.pictureGate = Completer<void>();
    final cache = MemoryCourseCache(keepsOffline: true);
    final source = _device(account, cache);
    LessonCatalog.useSourceForTest(source);
    await LessonCatalog.lessons();
    final oldPrefetch = source.prefetched;
    await _drain();
    List<String> pictures() =>
        account.downloads.where((p) => p.startsWith('img/')).toList();
    expect(pictures(), hasLength(4), reason: 'four workers wait on a picture');

    account.upload(_secondUpload(), 'lessons-v2');
    await _drain();
    gate.complete();
    await oldPrefetch;
    expect(pictures(), hasLength(4),
        reason: 'the superseded sync fetches no more pictures');

    // The four downloads in flight finished after the upload: none reaches the cache.
    expect(cache.files.keys.where((p) => p.startsWith('img/')), isEmpty,
        reason: 'a superseded download writes no picture');
    final index = json.decode(utf8.decode(cache.files['.index.json']!)) as Map;
    expect(index.keys.where((p) => (p as String).startsWith('img/')), isEmpty,
        reason: 'a superseded download writes no index entry');
    expect(index[kCourseLessonsFile], 'lessons-v1');
  });

  test('a picture downloaded before any upload reaches the cache', () async {
    account.pictures['P0.webp'] = 'pic-v1';
    account.files['img/P0.webp'] = Uint8List.fromList([7]);
    final cache = MemoryCourseCache(keepsOffline: true);
    final source = _device(account, cache);
    LessonCatalog.useSourceForTest(source);
    await LessonCatalog.lessons();
    await source.prefetched;
    expect(cache.files['img/P0.webp'], [7]);
    final index = json.decode(utf8.decode(cache.files['.index.json']!)) as Map;
    expect(index['img/P0.webp'], 'pic-v1');
  });

  for (final read in ['lessons', 'grammar']) {
    test(
        'after a sign-out and sign-in, a $read read of the cached course '
        'reopens the watch', () async {
      String? uid = 'alice';
      LessonCatalog.useSourceForTest(_device(
          account, MemoryCourseCache(keepsOffline: true),
          uid: () => uid));
      await LessonCatalog.lessons();
      await LessonCatalog.grammar();
      expect(account.watches, 1);

      // Firestore ends the listener once the account signs out: the watch stops.
      uid = null;
      account.watch.addError(const SocketException('permission-denied'));
      await _drain();
      expect(account.watch.hasListener, isFalse);

      // The same account signs in, and the catalog serves its parsed files.
      uid = 'alice';
      if (read == 'lessons') {
        await LessonCatalog.lessons();
      } else {
        await LessonCatalog.grammar();
      }
      expect(account.watches, 2, reason: 'the cached read reopens the watch');

      final before = LessonCatalog.changes.value;
      account.upload(_secondUpload(), 'lessons-v2');
      await _drain();
      expect(LessonCatalog.changes.value, before + 1);
    });
  }

  test('a cached read while signed out opens no watch', () async {
    String? uid = 'alice';
    final source =
        _device(account, MemoryCourseCache(keepsOffline: true), uid: () => uid);
    LessonCatalog.useSourceForTest(source);
    await LessonCatalog.lessons();
    uid = null;
    account.watch.addError(const SocketException('permission-denied'));
    await _drain();
    source.watch();
    expect(account.watches, 1);

    // Signed in again before any load of this account: the read itself starts the watch.
    final fresh = _device(account, MemoryCourseCache(keepsOffline: true),
        uid: () => 'alice');
    fresh.watch();
    expect(account.watches, 1, reason: 'no loaded course, so no watch yet');
  });

  test('two pictures of one file differ across an upload', () async {
    final source = _device(account, MemoryCourseCache(keepsOffline: true));
    LessonCatalog.useSourceForTest(source);
    await LessonCatalog.lessons();
    final before = source.picture('L02_00.webp');

    // The listener's first snapshot changes nothing, so the image cache key stays.
    account.watch.add(account.now());
    await _drain();
    expect(source.picture('L02_00.webp'), before);
    expect(source.picture('L02_00.webp').hashCode, before.hashCode);

    account.upload(_secondUpload(), 'lessons-v2');
    await _drain();
    final after = source.picture('L02_00.webp');
    expect(after, isNot(equals(before)),
        reason: 'the image cache must not show the old upload\'s picture');
    expect(source.picture('L02_00.webp'), after);
  });

  test('loaded offline, a newer manifest gives a new picture key', () async {
    final source = _device(account, _cachedFirstUpload(keepsOffline: true));
    LessonCatalog.useSourceForTest(source);
    account.online = false;
    await LessonCatalog.lessons();
    final before = source.picture('L02_00.webp');

    // The cached files are the newest, but a picture shown offline came from any copy.
    account.online = true;
    account.watch.add(account.now());
    await _drain();
    expect(source.picture('L02_00.webp'), isNot(equals(before)));
  });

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

  testWidgets(
      'the Library\'s Lessons list shows the new course with no restart',
      (tester) async {
    LessonCatalog.useSourceForTest(
        _device(account, MemoryCourseCache(keepsOffline: true)));
    SharedPreferences.setMockInitialValues(const {});
    debugSetSharedJpStore(JpStoreMemory());
    addTearDown(() => debugSetSharedJpStore(null));
    tester.view.physicalSize = const Size(1200, 12000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: QuietRoomLibraryWidget(
        articles: Stream<List<ArticlesRecord>>.value(const []),
      ),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await _settle(tester);

    // The rows of 第2課, read from the open course itself.
    Future<List<Lesson>> lessonsOfL02() async =>
        (await tester.runAsync(courseLessonSheets))!
            .firstWhere((s) => s.id == 'L02')
            .lessons;
    final before = await lessonsOfL02();
    final first = before.first;
    final row = find.byKey(libraryLessonRowKey(first.id));
    expect(
        find.descendant(of: row, matching: find.text(libraryLessonLine(first))),
        findsOneWidget);

    account.upload(_withoutItem('L02_00'), 'lessons-v2');
    await _settle(tester);
    final after = await lessonsOfL02();
    expect(after.expand((l) => l.items).length,
        before.expand((l) => l.items).length - 1,
        reason: 'the upload drops one word of 第2課');
    for (final l in after) {
      expect(
          find.descendant(
              of: find.byKey(libraryLessonRowKey(l.id)),
              matching: find.text(libraryLessonLine(l))),
          findsOneWidget,
          reason: 'the Lessons list reloads ${l.id} from the new course');
    }
  });

  testWidgets('the Sheets list widget shows the new course with no restart',
      (tester) async {
    LessonCatalog.useSourceForTest(
        _device(account, MemoryCourseCache(keepsOffline: true)));
    // The lesson 2 word count, counted from the words file itself.
    final words = json.decode(utf8.decode(_bytes(kCourseLessonsFile)))
        as Map<String, dynamic>;
    final lesson2 = (words['lessons'] as List)
        .cast<Map>()
        .firstWhere((l) => l['lesson'] == 2)['items'] as List;
    final n = lesson2.length;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StudiedSheetsList(
            store: JpStoreMemory(), goals: const EmptyGoalSource()),
      ),
    ));
    await _settle(tester);
    final sheet = find.byKey(ValueKey('sheet-${StudiedKind.words.wire}-2'));
    expect(find.descendant(of: sheet, matching: find.text('$n words')),
        findsOneWidget);

    account.upload(_withoutItem('L02_00'), 'lessons-v2');
    await _settle(tester);
    expect(find.descendant(of: sheet, matching: find.text('${n - 1} words')),
        findsOneWidget,
        reason: 'the Sheets list reloads the course the upload changed');
    expect(find.descendant(of: sheet, matching: find.text('$n words')),
        findsNothing);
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

  testWidgets('the open item page shows an error when the upload drops it',
      (tester) async {
    LessonCatalog.useSourceForTest(
        _device(account, MemoryCourseCache(keepsOffline: true)));
    final word = (await tester.runAsync(ItemCatalog.load))!
        .ofKind(ItemKind.word)
        .firstWhere((w) => w.id == 'L02_00');
    final heading = itemHeading(word);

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
    expect(find.text(heading), findsOneWidget);

    account.upload(_withoutItem(word.id), 'lessons-v2');
    await _settle(tester);
    expect((await tester.runAsync(ItemCatalog.load))!.byId(word.id), isNull);
    expect(find.text(heading), findsNothing,
        reason: 'the page never shows an item the course dropped');
    expect(find.textContaining('Could not open the item'), findsOneWidget);
  });
}
