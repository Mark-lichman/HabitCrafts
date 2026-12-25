// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// How your tree grows (plan 2026-12-19-navigation-and-journeys, Task 13, D16, PIN-16), from
// the prototype's NJGuide board. Onboarding teaches no tree word, so a learner meets each one in
// place, and this page is the reference behind each "i" note (Task 14 opens it from there). It
// shows:
//   * Five stages: each [ItemStage], first to last, with the icon and the name `stageName()`
//     shows (lesson_end_widget.dart, plan 2 D21), its status word and one plain line;
//   * Words you will see: water, plant, tick, surprise check, extra practice and Discuss with
//     Mari, each with one plain line.
// The tick needs, the check count and the check windows come from the mastery rule
// (attempt.dart, mastery_rule.dart), so the page restates it and cannot drift from it.
//
// [TreeGuidePage] is the route, `/quietRoomTreeGuide` (nav.dart), so a link or a web reload
// opens it. [openTreeGuide] is the one way the app opens it.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrCard, QrStudyScaffold, qrText;
import '/components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, kFormatCreditsNeeded;
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show kCheckWindows, kChecksToMaster;
import '/components/pages/quiet_room_mastery/probe_widgets.dart'
    show kFormatNames;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_end_widget.dart' show stageIcon, stageName;
import '/quiet_room/quiet_room_controls.dart';
import 'learning_tree.dart' show ItemStage;

/// The page title.
const String kTreeGuideTitle = 'How your tree grows';

/// The line under the title.
const String kTreeGuideLead =
    'Every word or pattern grows from a seed to a full tree.';

const String kTreeGuideStagesLabel = 'Five stages';
const String kTreeGuideTermsLabel = 'Words you will see';

/// The status word of [stage]: the state the stage stands for.
String treeGuideStatus(ItemStage stage) => switch (stage) {
      ItemStage.seed => 'Not met',
      ItemStage.leaves => 'Learning',
      ItemStage.bud => 'Left Learning',
      ItemStage.petals => 'In checks',
      ItemStage.blossom => 'Mastered',
    };

/// The plain line of [stage].
String treeGuideStageLine(ItemStage stage) => switch (stage) {
      ItemStage.seed =>
        'On a sheet you added. You have not met it yet. A lesson plants it.',
      ItemStage.leaves =>
        'You met it. Each format, ${_formatList(AttemptFormat.values)}, '
            'is one leaf. Right answers fill them with ticks.',
      ItemStage.bud => 'Every leaf is full. Now it waits for surprise checks.',
      ItemStage.petals =>
        'At least one surprise check is right, not all $kChecksToMaster yet.',
      ItemStage.blossom =>
        'All $kChecksToMaster surprise checks are right with no help.',
    };

/// "Pick, Hear, Say or Write".
String _formatList(List<AttemptFormat> formats) {
  final names = [for (final f in formats) kFormatNames[f]!];
  if (names.length < 2) return names.join();
  return '${names.sublist(0, names.length - 1).join(', ')} or ${names.last}';
}

/// "Pick needs 1 tick, Hear 3, Say 3 and Write 3.", from [kFormatCreditsNeeded].
String treeGuideTickNeeds() {
  final parts = [
    for (final f in AttemptFormat.values)
      '${kFormatNames[f]} ${kFormatCreditsNeeded[f]}',
  ];
  final first = AttemptFormat.values.first;
  final need = kFormatCreditsNeeded[first]!;
  parts[0] =
      '${kFormatNames[first]} needs $need ${need == 1 ? 'tick' : 'ticks'}';
  if (parts.length < 2) return '${parts.single}.';
  return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}.';
}

/// "2 to 5, then 5 to 12, then 12 to 21 days apart", from [kCheckWindows].
String treeGuideCheckWindows() => '${[
      for (final w in kCheckWindows) '${w.min} to ${w.max}'
    ].join(', then ')} '
    'days apart';

/// The words the app uses, each with its plain line, in page order.
List<(String, String)> treeGuideTerms() => [
      (
        'Water',
        'A review of something you know. "14 to water" means 14 reviews are due today.'
      ),
      (
        'Plant',
        'A new item from a lesson you started. "3 to plant" means 3 new items today.'
      ),
      (
        'Tick',
        'One right answer with no help. Each format earns at most one tick a day. '
            '${treeGuideTickNeeds()}'
      ),
      (
        'Surprise check',
        'A question with no warning, ${treeGuideCheckWindows()}. Only daily practice asks them.'
      ),
      (
        'Extra practice',
        "More cards after today's practice is done. It fills leaves but never asks a check."
      ),
      (
        'Discuss with Mari',
        'A mark on an item you want to raise in your next class.'
      ),
    ];

/// Opens How your tree grows over [context]: by route name under the app's router, or as a
/// plain page where no router is present (widget tests).
Future<void> openTreeGuide(BuildContext context) async {
  if (GoRouter.maybeOf(context) != null) {
    await context.pushNamed(TreeGuidePage.routeName);
    return;
  }
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const TreeGuidePage()));
}

/// How your tree grows: the five stages and the words you will see.
class TreeGuidePage extends StatelessWidget {
  const TreeGuidePage({super.key});

  static String routeName = 'quietRoomTreeGuide';
  static String routePath = '/quietRoomTreeGuide';

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final label =
        qrText(t, size: 13, weight: FontWeight.w600, color: t.inkMuted);
    final strong =
        qrText(t, size: 15.5, weight: FontWeight.w600, color: t.inkStrong);
    final body = qrText(t, size: 14.5, color: t.ink);
    return QrStudyScaffold(
      child: ListView(
        key: const ValueKey('tree-guide'),
        padding: const EdgeInsets.all(QuietRoomMetrics.gutter),
        children: [
          const QrHeading(kTreeGuideTitle),
          const SizedBox(height: QuietRoomMetrics.space8),
          Text(kTreeGuideLead, style: qrText(t, size: 16, color: t.inkMuted)),
          const SizedBox(height: QuietRoomMetrics.space24),
          QrCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                    header: true,
                    child: Text(kTreeGuideStagesLabel, style: label)),
                for (final stage in ItemStage.values)
                  Padding(
                    key: ValueKey('tree-guide-stage-${stage.name}'),
                    padding:
                        const EdgeInsets.only(top: QuietRoomMetrics.space12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(stageIcon(stage), size: 22, color: t.sage600),
                        const SizedBox(width: QuietRoomMetrics.space12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${stageName(stage)} · ${treeGuideStatus(stage)}',
                                  style: strong),
                              const SizedBox(height: QuietRoomMetrics.space4),
                              Text(treeGuideStageLine(stage), style: body),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: QuietRoomMetrics.space16),
          QrCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                    header: true,
                    child: Text(kTreeGuideTermsLabel, style: label)),
                for (final (term, line) in treeGuideTerms())
                  Padding(
                    padding:
                        const EdgeInsets.only(top: QuietRoomMetrics.space12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(term, style: strong),
                        const SizedBox(height: QuietRoomMetrics.space4),
                        Text(line, style: body),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
