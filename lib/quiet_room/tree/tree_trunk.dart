// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The shared tree trunk (plan 2026-12-26 two trees and design gaps, Task 1.1, #626, End
// state 1). Every tree in the app draws its trunk from this file:
//   * [TreeTrunk] lays the trunk out behind its child: down the middle, or at a left inset;
//   * [TreeTrunkPainter] paints the trunk;
//   * [TreeTwig] is the short line that joins a branch to the trunk.
// The goal tree (goal_tree_widget.dart) uses the centered trunk. The north star tree
// (north_star_tree_widget.dart) uses the trunk at a left inset. test/tree_trunk_test.dart fails
// when another file in lib/ declares a trunk painter or trunk layout class.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';

/// The trunk's default width.
const double kTreeTrunkWidth = 4;

/// A twig's thickness.
const double kTreeTwigThickness = 3;

/// The color of the trunk and its twigs.
Color treeBarkOf(QuietRoomTokens t) => t.brand300;

/// [child] with the trunk behind it, from its top to [bottom] above its foot.
///
/// With [left] null the trunk runs down the middle. Otherwise its left edge sits [left] in from
/// the child's left edge. [trunkKey] keys the box the trunk fills, so a test can find its rect.
class TreeTrunk extends StatelessWidget {
  const TreeTrunk({
    super.key,
    required this.child,
    this.trunkKey,
    this.width = kTreeTrunkWidth,
    this.left,
    this.bottom = 0,
  });

  final Widget child;
  final Key? trunkKey;
  final double width;
  final double? left;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final trunk = SizedBox(
      key: trunkKey,
      width: width,
      height: double.infinity,
      child: CustomPaint(
          painter:
              TreeTrunkPainter(color: treeBarkOf(QuietRoomTokens.of(context)))),
    );
    return Stack(children: [
      if (left case final inset?)
        Positioned(left: inset, top: 0, bottom: bottom, child: trunk)
      else
        Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: bottom,
            child: Center(child: trunk)),
      child,
    ]);
  }
}

/// The trunk: fills its box with the bark color.
class TreeTrunkPainter extends CustomPainter {
  const TreeTrunkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = color);

  @override
  bool shouldRepaint(TreeTrunkPainter old) => old.color != color;
}

/// A twig [length] long that joins a branch to the trunk.
class TreeTwig extends StatelessWidget {
  const TreeTwig({super.key, required this.length});

  final double length;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: length,
        height: kTreeTwigThickness,
        child: ColoredBox(color: treeBarkOf(QuietRoomTokens.of(context))),
      );
}
