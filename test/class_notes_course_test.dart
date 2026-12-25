// The app reads class points and class words (design update plan 2026-12-06, Task 17, End
// state 11).
//
// Task 16 lets the pipeline publish one more course input, `class_notes.json`: a class point
// (`class.L35.1`) joins its lesson's `points` after Mari's points, and a class word
// (`class_L35_1`) joins its lesson's word list with no picture. Both get a catalog row whose
// `from` names `class_notes.json`. Nothing else in the two course files changes shape.
//
// This file loads such a course through the app's own course source, then checks each screen
// that reads the catalog: the course sheets of 第34課 and 第35課 hold the class words and the
// class point, each sheet lesson page lists the ones its lesson holds and its Review these
// asks them (plan 2026-12-19-navigation-and-journeys, Task 6, which deleted the numbered
// lesson path and lesson page), the Topics search finds them, the item page
// opens them, and a Review session asks them on the real cards. No screen parses the `mari.`
// prefix, and no screen needs a word picture, so the app reads them as it reads Mari's points
// and the Langoal words, with no app change (PIN-5). The source serves no class-word picture,
// so the Review session test shows the word card hides the failed load.
//
// The course below is the made-up test course with a made-up class notes layer on top. It is
// not course material (plan 2026-11-30, D4).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart'
    show DayRecord;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/topics_widget.dart';
import 'package:habit_craft/quiet_room/course_source.dart'
    show kCourseGrammarFile, kCourseLessonsFile;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart'
    show Lesson, LessonSheet;
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart' show FormatTickDots;

import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;
import 'support/fake_pronunciation.dart';

Map<String, dynamic> _read(String name) =>
    json.decode(File('$kTestCourseDir/$name').readAsStringSync())
        as Map<String, dynamic>;

/// The class point of 第35課, as `class_notes.json` would publish it: the same keys as one of
/// Mari's points, so the same draft rules hold (two examples, kana and kanji twins).
const String kClassPointId = 'class.L35.1';
const String kClassPointSummary = 'Pick the right if word for the moment';
const String kClassPointAnswer = 'ついたら';
final Map<String, dynamic> classPoint = {
  'id': kClassPointId,
  'pattern': 'と／ば／たら（if and when）',
  'goal': 'Choose how to say if or when',
  'uses': ['condition', 'contrast'],
  'prereqs': ['conj.conditional'],
  'example': 'はるに なると、はなが さきます。',
  'explain':
      'と is what always follows, ば sets a condition, たら is one moment after another.',
  'form': 'じしょForm + と · ばForm · たForm + ら',
  'note': 'Only たら takes a request after it.',
  'examples': [
    {
      'jp': 'はるに なると、はなが さきます。',
      'jp_ruby': '春{はる}に なると、花{はな}が 咲{さ}きます。',
      'en': 'When spring comes, the flowers bloom.',
      'jp_speech': '春{はる}に なると、花{はな}が 咲{さ}きます。',
    },
    {
      'jp': 'えきに ついたら、でんわして ください。',
      'jp_ruby': '駅{えき}に 着{つ}いたら、電話{でんわ}して ください。',
      'en': 'Call me when you get to the station.',
      'jp_speech': '駅{えき}に 着{つ}いたら、電話{でんわ}して ください。',
    },
  ],
  'practice': [
    {
      'kind': 'fill',
      'prompt': 'えきに ＿＿、でんわして ください。',
      'prompt_ruby': '駅{えき}に ＿＿、電話{でんわ}して ください。',
      'en': 'Call me when you get to the station.',
      'answer': kClassPointAnswer,
      'answer_ruby': '着{つ}いたら',
      'accepted': [],
      'accepted_ruby': [],
      'hint': 'A request follows, so たら',
      'sentence_speech': '駅{えき}に 着{つ}いたら、電話{でんわ}して ください。',
    },
    {
      'kind': 'choose',
      'prompt': 'ボタンを ＿＿、ふたが あきます。',
      'prompt_ruby': 'ボタンを ＿＿、蓋{ふた}が 開{あ}きます。',
      'en': 'When you press the button, the lid opens.',
      'answer': 'おすと',
      'answer_ruby': '押{お}すと',
      'options': ['おすと', 'おして', 'おした'],
      'options_ruby': ['押{お}すと', '押{お}して', '押{お}した'],
      'accepted': [],
      'accepted_ruby': [],
      'hint': 'It always happens, so と.',
      'sentence_speech': 'ボタンを 押{お}すと、蓋{ふた}が 開{あ}きます。',
    },
    {
      'kind': 'choose',
      'prompt': 'やすく ＿＿、かいます。',
      'prompt_ruby': '安{やす}く ＿＿、買{か}います。',
      'en': 'If it is cheap, I will buy it.',
      'answer': 'なれば',
      'answer_ruby': 'なれば',
      'options': ['なれば', 'なって', 'なる'],
      'options_ruby': ['なれば', 'なって', 'なる'],
      'accepted': [],
      'accepted_ruby': [],
      'hint': 'A condition, so ば.',
      'sentence_speech': '安{やす}く なれば、買{か}います。',
    },
  ],
};

/// The class words, by lesson: an id of `class_L<n>_<k>` and no picture (D11).
final Map<int, List<Map<String, dynamic>>> classWords = {
  34: [
    {
      'id': 'class_L34_1',
      'kana': 'くみたてる',
      'gloss': 'to put together',
      'kanji': ['組み立てる'],
    },
    {
      'id': 'class_L34_2',
      'kana': 'せつめいしょ',
      'gloss': 'instruction leaflet',
      'kanji': ['説明書'],
    },
  ],
  35: [
    {
      'id': 'class_L35_1',
      'kana': 'ふた',
      'gloss': 'lid',
      'kanji': ['蓋']
    },
    {
      'id': 'class_L35_2',
      'kana': 'みなと',
      'gloss': 'harbour',
      'kanji': ['港']
    },
    {
      'id': 'class_L35_3',
      'kana': 'さく',
      'gloss': 'to bloom',
      'kanji': ['咲く'],
      'context': 'はなが',
    },
  ],
};

/// The made-up grammar file with the class point in 第35課, after Mari's points, and the
/// catalog rows that name `class_notes.json`.
String classGrammarFile() {
  final g = _read('jp_grammar.json');
  final l35 = (g['grammar'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((l) => l['lesson'] == 35);
  (l35['points'] as List).add(classPoint);
  (g['catalog'] as List).addAll([
    {
      'id': kClassPointId,
      'type': 'grammar_point',
      'source': 'class',
      'lesson': 35,
      'title': classPoint['pattern'],
      'summary': kClassPointSummary,
      'uses': classPoint['uses'],
      'search': [classPoint['example']],
      'from': ['class_notes.json'],
      'open': {'screen': 'grammar', 'lesson': 35, 'point': kClassPointId},
    },
    for (final MapEntry(key: n, value: words) in classWords.entries)
      {
        'id': 'vocab.L$n',
        'type': 'vocabulary',
        'source': 'class',
        'lesson': n,
        'title': '第$n課 words',
        'summary': '${words.length} words',
        'uses': [],
        'search': [
          for (final w in words) ...[w['gloss'], w['kana']]
        ],
        'from': ['class_notes.json'],
        'open': {'screen': 'vocabulary', 'lesson': n},
      },
  ]);
  return json.encode(g);
}

/// The made-up words file with a 第34課 and a 第35課 list that hold only class words.
String classLessonsFile() {
  final l = _read('jp_lessons.json');
  final lessons = (l['lessons'] as List).cast<Map<String, dynamic>>();
  for (final MapEntry(key: n, value: words) in classWords.entries) {
    lessons.add({'lesson': n, 'source': 'class_notes.json', 'items': words});
  }
  l['itemCount'] = (l['itemCount'] as int) +
      classWords.values.fold<int>(0, (n, w) => n + w.length);
  return json.encode(l);
}

const int today = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// The course as the app loaded it: the raw grammar file and the item catalog.
late Map<String, dynamic> grammar;
late ItemCatalog catalog;

List<String> idsOf(ItemKind kind, int lesson) => [
      for (final i in catalog.ofKind(kind))
        if (i.lesson == lesson) i.id
    ];

List<String> classWordIds(int lesson) =>
    [for (final w in classWords[lesson]!) w['id'] as String];

/// The course's sheets, cut into lessons, as the app loaded them (`courseLessonSheets`).
late List<LessonSheet> sheets;

/// The course sheet of 第[n]課.
LessonSheet sheetOf(int n) => sheets.firstWhere((s) => s.number == n);

/// The item ids of every lesson of [sheet].
List<String> itemIdsOf(LessonSheet sheet) =>
    [for (final l in sheet.lessons) ...l.items.map((i) => i.id)];

/// The sheet lesson that holds the item [id].
Lesson lessonHolding(String id) => sheets
    .expand((s) => s.lessons)
    .firstWhere((l) => l.items.any((i) => i.id == id));

/// The sheet lesson page of [lessonId] over [store]. A new key each time, so a second pump
/// builds a fresh page.
Widget sheetPage(JpStoreMemory store, String lessonId) => SheetLessonPage(
      key: UniqueKey(),
      lessonId: lessonId,
      store: store,
      sheets: sheets,
      catalog: catalog,
      clock: FixedClock(at(today)),
      probeBuilder: fakeProbe,
    );

/// The fake probe: the item id and two answers.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  DrillAnswer draft(Grade g) => DrillAnswer(
      itemId: r.item.id,
      probeId: probe.id,
      template: probe.template,
      production: probe.production,
      selfGraded: probe.selfGraded,
      grade: g,
      hintLevel: 0);
  return Column(children: [
    Text('probe ${r.item.id}'),
    for (final g in [Grade.clear, Grade.wrong])
      TextButton(
          onPressed: () => r.onAnswer(draft(g)),
          child: Text('answer ${g.name}')),
  ]);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> tapText(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1000, 12000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await settle(tester);
}

/// The row keyed `item-<id>`, with [title] inside it.
void expectRow(String id, String title) {
  final row = find.byKey(ValueKey('item-$id'));
  expect(row, findsOneWidget, reason: id);
  expect(find.descendant(of: row, matching: find.text(title)), findsOneWidget,
      reason: '$id is titled "$title"');
}

DayPlan planOf(List<ItemDef> items) => DayPlan(
      day: today,
      builtAtUtc: at(today).toUtc(),
      entries: [
        for (final i in items)
          QueueEntry(
              itemId: i.id,
              kind: i.kind,
              section: PlanSection.practice,
              costSeconds: 10,
              wasDue: true,
              lesson: i.lesson),
      ],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.none,
      stretchOffer: false,
      stretchEntries: const [],
      catchUpOffer: false,
      catchUpEntries: const [],
    );

/// The test course with no class-word pictures: a class word has none (D11), so each
/// `class_` picture fails to load, as a missing file fails on the phone. Every other
/// picture still shows. [asked] records each picture file a screen asks for.
class NoClassPictureSource extends FixtureCourseSource {
  NoClassPictureSource({super.files});

  final List<String> asked = [];

  @override
  ImageProvider picture(String file) {
    asked.add(file);
    return file.startsWith('class_')
        ? MissingPicture(file)
        : super.picture(file);
  }
}

/// A picture whose load fails, as a course picture with no file does.
class MissingPicture extends ImageProvider<MissingPicture> {
  const MissingPicture(this.file);

  final String file;

  @override
  Future<MissingPicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<MissingPicture>(this);

  @override
  ImageStreamCompleter loadImage(
          MissingPicture key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
          Future<ImageInfo>.error(StateError('$file: no such picture')));

  @override
  bool operator ==(Object other) =>
      other is MissingPicture && other.file == file;

  @override
  int get hashCode => file.hashCode;
}

late NoClassPictureSource source;

void main() {
  setUpAll(() async {
    holdHttpRequests();
    // The course comes through the app's own source and loaders, as on the phone.
    LessonCatalog.useSourceForTest(source = NoClassPictureSource(files: {
      kCourseGrammarFile: classGrammarFile(),
      kCourseLessonsFile: classLessonsFile(),
    }));
    grammar = (await LessonCatalog.grammar()).raw;
    catalog = await ItemCatalog.load();
    sheets = await courseLessonSheets();
  });
  tearDownAll(
      () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));

  group('the loaded course', () {
    test('holds the class point after Mari\'s points of 第35課', () {
      final point = catalog.byId(kClassPointId)!;
      expect(point.kind, ItemKind.grammar);
      expect(point.lesson, 35);
      final l35 = idsOf(ItemKind.grammar, 35);
      expect(l35.length, greaterThan(1), reason: 'Mari has points in 第35課');
      expect(l35.last, kClassPointId, reason: 'D10: after Mari\'s points');
      expect(l35.where((id) => id.startsWith('mari.')).length, l35.length - 1);
      // The same probes as a Mari point: its practice items, a say card each, its examples.
      final mari = catalog.byId(l35.first)!;
      expect(point.formats, mari.formats);
      expect(point.scoredProbes.length, 6);
      expect(point.probes.where((p) => p.template == kSayItTemplate).length, 2);
    });

    test('holds the class words under 第34課 and 第35課, keyed by their own id',
        () async {
      for (final n in classWords.keys) {
        expect(idsOf(ItemKind.word, n), classWordIds(n), reason: '第$n課');
      }
      final lid = catalog.byId('class_L35_1')!;
      expect(lid.title, 'ふた');
      // A Langoal word has every format; a class word has the same, with no picture.
      final langoal = catalog.ofKind(ItemKind.word).first;
      expect(lid.formats, langoal.formats);
      final lessons = await LessonCatalog.lessons();
      for (final n in classWords.keys) {
        for (final w in lessons.lessonByNumber(n)!.items) {
          expect(w.image, isNull, reason: w.id);
          expect(w.itemId, w.id, reason: 'no picture, so its own id');
        }
      }
    });
  });

  // The numbered lesson path and lesson page are gone (plan
  // 2026-12-19-navigation-and-journeys, Task 6). The class items now show on the sheet lesson
  // pages of the course sheets L34 and L35.
  group('the sheet lessons', () {
    test(
        'the sheets of 第34課 and 第35課 hold every class word, and 第35課 the '
        'class point after Mari\'s points', () {
      for (final n in classWords.keys) {
        final ids = itemIdsOf(sheetOf(n));
        expect(ids, containsAll(classWordIds(n)), reason: '第$n課');
      }
      final l35 = itemIdsOf(sheetOf(35));
      expect(l35, contains(kClassPointId));
      for (final id in idsOf(ItemKind.grammar, 35)) {
        expect(l35, contains(id), reason: 'every point of 第35課: $id');
      }
    });

    testWidgets(
        'the sheet lesson page lists the class point and each class word in '
        'its lesson', (tester) async {
      final ids = [
        kClassPointId,
        for (final n in classWords.keys) ...classWordIds(n)
      ];
      for (final id in ids) {
        final lesson = lessonHolding(id);
        await pumpScreen(tester, sheetPage(JpStoreMemory(), lesson.id));
        final row = find.byKey(sheetLessonItemKey(id));
        expect(row, findsOneWidget, reason: '$id on ${lesson.id}');
        final label = lesson.items.firstWhere((i) => i.id == id).listLabel;
        expect(find.descendant(of: row, matching: find.text(label)),
            findsOneWidget,
            reason: '$id is titled "$label"');
      }
      expect(
          lessonHolding(kClassPointId)
              .items
              .firstWhere((i) => i.id == kClassPointId)
              .label,
          'と／ば／たら（if and when）');
      for (final n in classWords.keys) {
        for (final w in classWords[n]!) {
          final id = w['id'] as String;
          expect(lessonHolding(id).items.firstWhere((i) => i.id == id).label,
              w['kana'],
              reason: id);
        }
      }
    });

    testWidgets('Review these asks the due class point and class word',
        (tester) async {
      for (final id in [kClassPointId, 'class_L35_1']) {
        final store = JpStoreMemory();
        await store.appendSeed(id, today - 1, atUtc: at(today - 2).toUtc());
        final lesson = lessonHolding(id);
        // A fresh app each time, so the last practice page is not still on top.
        await tester.pumpWidget(const SizedBox());
        await pumpScreen(tester, sheetPage(store, lesson.id));

        expect(find.text(sheetDueTodayLine(1)), findsOneWidget, reason: id);
        final review = find.byKey(sheetLessonPartKey(SheetLessonPart.review));
        await tester.ensureVisible(review);
        await tester.tap(review);
        await settle(tester);
        expect(find.text('probe $id'), findsOneWidget);
        await tapText(tester, 'answer clear');

        final a = (await store.attempts(itemId: id)).single;
        expect(a.source, Source.review, reason: id);
        expect(a.grade, Grade.clear, reason: id);
      }
    });
  });

  group('the Topics search', () {
    testWidgets('finds the class point and a class word', (tester) async {
      await pumpScreen(
          tester,
          QuietRoomTopicsWidget(
            store: JpStoreMemory(),
            catalog: catalog,
            grammar: grammar,
            clock: FixedClock(at(today)),
            probeBuilder: fakeProbe,
          ));

      await tester.enterText(find.byType(TextField), kClassPointSummary);
      await settle(tester);
      expectRow(kClassPointId, 'と／ば／たら（if and when）');

      await tester.enterText(find.byType(TextField), 'lid');
      await settle(tester);
      expectRow('class_L35_1', 'ふた');

      await tester.enterText(find.byType(TextField), 'みなと');
      await settle(tester);
      expectRow('class_L35_2', 'みなと');
    });
  });

  group('the item page', () {
    Widget itemPage(String id) => ItemDetailWidget(
          itemId: id,
          store: JpStoreMemory(),
          catalog: catalog,
          clock: FixedClock(at(today)),
          probeBuilder: fakeProbe,
        );

    testWidgets('opens the class point and practises it', (tester) async {
      await pumpScreen(tester, itemPage(kClassPointId));
      expect(find.text('と／ば／たら（if and when）'), findsOneWidget);
      expect(find.byType(FormatTickDots), findsWidgets,
          reason: 'tick dots per format, as on a Mari point');
      await tapText(tester, kPracticeNow);
      expect(find.text('probe $kClassPointId'), findsOneWidget);
    });

    testWidgets('opens a class word and practises it', (tester) async {
      await pumpScreen(tester, itemPage('class_L34_1'));
      expect(find.text('くみたてる'), findsOneWidget);
      for (final f in AttemptFormat.values) {
        expect(
            find.byWidgetPredicate(
                (w) => w is FormatTickDots && w.format == f && !w.lacks),
            findsOneWidget,
            reason: '${f.name}: a class word has every format');
      }
      await tapText(tester, kPracticeNow);
      expect(find.text('probe class_L34_1'), findsOneWidget);
    });
  });

  group('a Review session on the real cards', () {
    Future<void> pumpSession(WidgetTester tester, ItemDef item) async {
      final store = JpStoreMemory();
      await store.putDay(DayRecord(day: today, plan: planOf([item]).encode()));
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SessionWidget(
            plan: planOf([item]),
            store: store,
            clock: FixedClock(at(today)),
            catalog: catalog,
            probeBuilder: standardProbeBuilder(
                grammar: grammar, pronunciation: FakePronunciation()),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump();
      }
    }

    testWidgets('asks the class point from its own practice rows',
        (tester) async {
      await pumpSession(tester, catalog.byId(kClassPointId)!);
      final prompts = [
        for (final p in classPoint['practice'] as List)
          keepBlankWhole(p['prompt'] as String)
      ];
      expect(
          prompts.where((p) => find.text(p).evaluate().isNotEmpty), isNotEmpty,
          reason: 'the card shows one of the class point\'s sentences');
    });

    testWidgets('asks a class word from its meaning', (tester) async {
      source.asked.clear();
      await pumpSession(tester, catalog.byId('class_L35_1')!);
      expect(find.text('lid'), findsWidgets);
      // The card asks for the word's picture, which has no file, and hides the failed load.
      expect(source.asked, contains('class_L35_1.webp'));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the class point\'s fill card names the point and never the answer '
        '(End state 7)', (tester) async {
      final item = catalog.byId(kClassPointId)!;
      final index = item.scoredProbes.toList().indexWhere((p) => p.id == 'p0');
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final build = standardProbeBuilder(
          grammar: grammar, pronunciation: FakePronunciation());
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: Builder(
                      builder: (context) => build(
                          context,
                          SessionProbeRequest(
                              item: item,
                              state: MasteryState.initial(item.id),
                              answered: index,
                              rotate: true,
                              onAnswer: (_) {})))))));
      await tester.pump();
      expect(find.byType(TypedFillProbe), findsOneWidget);
      final cue = find.byKey(kFillCueKey);
      expect(cue, findsOneWidget);
      final text = (cue.evaluate().single.widget as Text).data!;
      expect(text, contains(itemHeading(item)));
      expect(text.contains(kClassPointAnswer), isFalse);
    });
  });
}
