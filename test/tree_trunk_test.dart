// The shared tree trunk (plan 2026-12-26 two trees and design gaps, Task 1.1, #626, End state 1,
// PIN-10).
//
// lib/quiet_room/tree/tree_trunk.dart holds the trunk layout ([TreeTrunk]), its painter
// ([TreeTrunkPainter]) and the twig that joins a branch to it ([TreeTwig]). The goal tree and the
// north star tree both call it. This test:
//   * draws the trunk at a phone width and at `kWideLayoutBreakpoint`, against saved reference
//     images under test/goldens/. The images hold only flat boxes, no text, so they match on
//     every platform. After a deliberate change to the trunk, run
//     `flutter test --update-goldens test/tree_trunk_test.dart` and review the new images;
//   * scans lib/ and fails when a file other than the shared file declares a trunk painter or a
//     trunk layout class;
//   * checks that both kept tree widgets call the shared file.
// The two retiring widgets (the starter tree and Your tree) kept their own trunk code until
// Phase 3 deleted them (Task 3.1). The scan exempts no file, and a test asserts so.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/tree/session_layout.dart'
    show kWideLayoutBreakpoint;
import 'package:habit_craft/quiet_room/tree/tree_trunk.dart';

/// The one file that may declare trunk drawing.
const sharedTrunkFile = 'lib/quiet_room/tree/tree_trunk.dart';

/// The files the scan skips. Phase 3 deleted the two retiring widgets (Task 3.1, PIN-10), so
/// none is left, and a test below keeps it so.
const Set<String> exemptTrunkFiles = {};

/// The kept tree widgets, which must draw their trunk through the shared file.
const keptTreeFiles = [
  'lib/quiet_room/goals/goal_tree_widget.dart',
  'lib/quiet_room/goals/north_star_tree_widget.dart',
];

/// A class whose name holds "Trunk": a trunk painter or a trunk layout.
final trunkClass =
    RegExp(r'^\s*(?:\w+\s+)*class\s+(\w*Trunk\w*)', multiLine: true);

/// A phone's logical size.
const phoneSize = Size(390, 844);

/// A tree drawn from flat boxes: a centered trunk with a node, two branch rows and a roots box
/// (the goal tree's shape), then a trunk at the left with two branches (the north star tree's).
Widget trunkBoard(double width) {
  Widget block(double height, {Color color = const Color(0xFFDDE6EE)}) =>
      SizedBox(height: height, child: ColoredBox(color: color));
  Widget side({required bool left}) => Row(children: [
        if (!left) const TreeTwig(length: 10),
        Expanded(child: block(40)),
        if (left) const TreeTwig(length: 10),
      ]);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.light),
    home: ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TreeTrunk(
                  trunkKey: const ValueKey('golden-center-trunk'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                          child: SizedBox(
                              width: 120,
                              child:
                                  block(40, color: const Color(0xFFF3E6C4)))),
                      const SizedBox(height: 16),
                      for (var row = 0; row < 2; row++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(children: [
                            Expanded(child: side(left: true)),
                            const SizedBox(width: kTreeTrunkWidth),
                            Expanded(child: side(left: false)),
                          ]),
                        ),
                      block(30, color: const Color(0xFFE4EEDF)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TreeTrunk(
                  trunkKey: const ValueKey('golden-left-trunk'),
                  width: 3,
                  left: 14,
                  bottom: 12,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        for (var i = 0; i < 2; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(children: [
                              const TreeTwig(length: 14),
                              Expanded(child: block(36)),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> pumpBoard(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(trunkBoard(size.width));
}

void main() {
  group('the shared trunk draws the same at both sizes', () {
    for (final (name, size) in [
      ('phone', phoneSize),
      ('wide', const Size(kWideLayoutBreakpoint, 844)),
    ]) {
      testWidgets('at the $name size', (tester) async {
        await pumpBoard(tester, size);

        // The centered trunk runs down the middle of its column, top to bottom.
        final center =
            tester.getRect(find.byKey(const ValueKey('golden-center-trunk')));
        expect(center.width, kTreeTrunkWidth);
        expect(center.center.dx, size.width / 2);
        // The left trunk sits at its inset and stops short of the foot.
        final left =
            tester.getRect(find.byKey(const ValueKey('golden-left-trunk')));
        expect(left.width, 3);
        expect(left.left, 20 + 14);
        expect(find.byType(TreeTwig), findsNWidgets(6));

        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/tree_trunk_$name.png'));
      });
    }
  });

  test('the painter repaints only when its color changes', () {
    const a = TreeTrunkPainter(color: Color(0xFF000000));
    expect(a.shouldRepaint(const TreeTrunkPainter(color: Color(0xFF000000))),
        isFalse);
    expect(a.shouldRepaint(const TreeTrunkPainter(color: Color(0xFF111111))),
        isTrue);
  });

  test('only the shared file declares a trunk painter or trunk layout class',
      () {
    expect(File(sharedTrunkFile).existsSync(), isTrue);
    final found = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path == sharedTrunkFile || exemptTrunkFiles.contains(path)) continue;
      for (final m in trunkClass.allMatches(entity.readAsStringSync())) {
        found.add('$path: ${m.group(1)}');
      }
    }
    expect(found, isEmpty,
        reason: 'Trunk drawing belongs in $sharedTrunkFile only.');
    // The scan sees the shared file's own classes, so a broken pattern cannot pass empty.
    final shared = trunkClass
        .allMatches(File(sharedTrunkFile).readAsStringSync())
        .map((m) => m.group(1))
        .toSet();
    expect(shared, containsAll(['TreeTrunk', 'TreeTrunkPainter']));
  });

  test('the scan exempts no file, and the retired tree widgets are gone', () {
    expect(exemptTrunkFiles, isEmpty);
    for (final path in [
      'lib/quiet_room/goals/starter_tree_widget.dart',
      'lib/quiet_room/tree/your_tree_widget.dart',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: '$path is retired');
    }
  });

  test('the scan pattern catches a private trunk painter and layout', () {
    const sample = '''
class _OnTrunk extends StatelessWidget {}
final class _TrunkPainter extends CustomPainter {}
class Branch {}
''';
    expect(trunkClass.allMatches(sample).map((m) => m.group(1)),
        ['_OnTrunk', '_TrunkPainter']);
  });

  test('both kept tree widgets draw their trunk through the shared file', () {
    for (final path in keptTreeFiles) {
      final src = File(path).readAsStringSync();
      expect(src, contains("tree/tree_trunk.dart'"), reason: path);
      expect(src, contains('TreeTrunk('), reason: path);
      expect(src, contains('TreeTwig('), reason: path);
    }
  });
}
