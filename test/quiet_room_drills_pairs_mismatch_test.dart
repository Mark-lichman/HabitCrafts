// The pairs drill on an asset whose pairs and verb_pair catalog rows do not line up (S4).
//
// pipeline/jp refuses such an asset before it ships, and the item catalog refuses it at
// load. The drill is the last guard: with no ids to write under, a mark must never read as
// credited. It reports the StateError once, through reportCaught, tells the learner on each
// mark, and writes nothing.
//
// Its own file: LessonCatalog caches a load in a static, so the altered grammar file is
// served through its own course source (course_fixture.dart), which this file's one test
// puts back when it ends.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/quiet_room/course_source.dart'
    show kCourseGrammarFile;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart';

/// The test course's grammar file with one verb_pair catalog row removed, so the pairs and
/// the rows no longer line up.
Map<String, dynamic> _mismatchedGrammar() {
  final doc = readLessonFile();
  final catalog = (doc['catalog'] as List).cast<Map<String, dynamic>>();
  final last = catalog.lastWhere((c) => c['type'] == 'verb_pair');
  catalog.remove(last);
  return doc;
}

/// Serves [grammar] as the course's grammar file, and the rest of the test course as is.
void _serveGrammar(Map<String, dynamic> grammar) {
  LessonCatalog.useSourceForTest(
      FixtureCourseSource(files: {kCourseGrammarFile: json.encode(grammar)}));
  addTearDown(
      () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
}

void main() {
  testWidgets(
      'pairs on a mismatched asset: the mismatch is reported once, each mark '
      'tells the learner, the card shows its mark, and nothing is written',
      (tester) async {
    final grammar = _mismatchedGrammar();
    // The premise: the test course lines up and the altered file does not.
    expect(() => pairItemIds(readLessonFile()), returnsNormally);
    expect(() => pairItemIds(grammar), throwsStateError);
    _serveGrammar(grammar);

    final reports = <(Object, String)>[];
    debugIsWebOverride = false;
    debugCrashRecorderOverride =
        (error, stack, {required String reason, required bool fatal}) async {
      reports.add((error, reason));
    };
    addTearDown(() {
      debugIsWebOverride = null;
      debugCrashRecorderOverride = null;
    });
    final store = JpStoreMemory();
    final recorder = AttemptRecorder.on(store);
    await pumpStudyScreen(
        tester, QuietRoomDrillsWidget(mode: 'pairs', recorder: recorder));
    final pairs = (grammar['pairs'] as List).length;
    expect(find.text('を ?'), findsNWidgets(pairs),
        reason: 'the drill opened on the altered asset');

    await tester.tap(find.text('を ?').first);
    await tester.pump();
    await tester.tap(find.text('Got it'));
    await tester.pump();

    expect(reports, hasLength(1));
    expect(reports.single.$1, isA<StateError>());
    expect(reports.single.$2,
        'quiet room drills: while mapping the verb pairs to items');
    await tester.pump();
    expect(find.text(kAnswerNotSaved), findsOneWidget);
    expect(find.text('Marked as got it.'), findsOneWidget);
    await recorder.idle;
    expect(await store.attempts(), isEmpty);

    // A second mark: the learner is told again, and the mismatch is not reported twice.
    reports.clear();
    await tester.tap(find.text('を ?').first);
    await tester.pump();
    await tester.tap(find.text('Missed it'));
    await tester.pump();
    expect(reports, isEmpty);
    expect(find.text('Marked as missed.'), findsOneWidget);
    await recorder.idle;
    expect(await store.attempts(), isEmpty);
  });
}
