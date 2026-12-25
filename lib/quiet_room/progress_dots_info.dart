// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// What the ticks mean (plan 2026-12-11-onboarding, Task 16, #321). The cards draw a row of
// tick marks per format (progress_marks.dart, `FormatTickRow`), and the item page draws them in
// its format pills (tree/item_tree_widget.dart, `FormatTickDots`). A new learner could not tell
// what they meant. One text explains them:
//   * [ProgressDotsInfoButton]: the "i" beside the format pills on the item page
//     (item_detail_widget.dart passes it to the item tree). A tap opens the text in a dialog;
//   * [ProgressDotsInfoCard]: the text in a card, with an example row of ticks.
// The text is [kProgressDotsLines]: one tick is one right answer without help, each format
// earns at most one tick a day, and Learning ends when every format has all its ticks. Every
// learner string says ticks, never dots (plan 2026-12-19-navigation-and-journeys, Task 13,
// D10). The code names keep "dots" for the drawn marks. The text restates the Learning rule in
// mastery_rule.dart and changes nothing in it.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrCard, qrText;
import '/components/pages/quiet_room_mastery/attempt.dart' show AttemptFormat;
import '/flutter_flow/quiet_room.dart';
import 'progress_marks.dart' show FormatTickRow;
import 'quiet_room_controls.dart';

/// The title over the ticks text, and the "i" button's screen reader label.
const String kProgressDotsTitle = 'What the ticks mean';

/// What the ticks mean, one sentence a line.
const List<String> kProgressDotsLines = [
  'One tick is one right answer without help.',
  'Each format earns at most one tick a day.',
  'Learning ends when every format has all its ticks.',
];

/// The label that closes the dialog of the "i" button.
const String kProgressDotsCloseLabel = 'Got it';

/// The ticks of the example row on [ProgressDotsInfoCard]: one tick earned in two formats.
const Map<AttemptFormat, int> kProgressDotsExample = {
  AttemptFormat.pick: 1,
  AttemptFormat.write: 1,
};

/// The ticks text: [kProgressDotsLines], one paragraph each.
class ProgressDotsText extends StatelessWidget {
  const ProgressDotsText({super.key});

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in kProgressDotsLines)
          Padding(
            padding: const EdgeInsets.only(top: QuietRoomMetrics.space4),
            child: Text(line, style: qrText(t, size: 14.5, color: t.ink)),
          ),
      ],
    );
  }
}

/// The card that explains the ticks: the title, an example row of ticks and the text.
class ProgressDotsInfoCard extends StatelessWidget {
  const ProgressDotsInfoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return QrCard(
      key: const ValueKey('progress-dots-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kProgressDotsTitle,
              style: qrText(t,
                  size: 15.5, weight: FontWeight.w600, color: t.inkStrong)),
          const SizedBox(height: QuietRoomMetrics.space12),
          FormatTickRow(
              ticks: kProgressDotsExample,
              formats: AttemptFormat.values.toSet()),
          const SizedBox(height: QuietRoomMetrics.space8),
          const ProgressDotsText(),
        ],
      ),
    );
  }
}

/// Opens the ticks text in a dialog over [context].
Future<void> showProgressDotsInfo(BuildContext context) => showDialog<void>(
      context: context,
      builder: (dialog) {
        final t = QuietRoomTokens.of(dialog);
        return AlertDialog(
          key: const ValueKey('progress-dots-dialog'),
          backgroundColor: t.surface,
          title: Text(kProgressDotsTitle,
              style: qrText(t,
                  size: 17, weight: FontWeight.w600, color: t.inkStrong)),
          content: const ProgressDotsText(),
          actions: [
            QrSecondaryButton(
              label: kProgressDotsCloseLabel,
              onPressed: () => Navigator.of(dialog).pop(),
            ),
          ],
        );
      },
    );

/// The "i" beside a ticks line. A tap opens the ticks text ([showProgressDotsInfo]). It is at
/// least [QuietRoomMetrics.targetMin] square.
class ProgressDotsInfoButton extends StatelessWidget {
  const ProgressDotsInfoButton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    // excludeSemantics drops the InkWell's own tap action, so the Semantics carries it.
    return Semantics(
      button: true,
      label: kProgressDotsTitle,
      onTap: () => showProgressDotsInfo(context),
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('progress-dots-info'),
        customBorder: const CircleBorder(),
        onTap: () => showProgressDotsInfo(context),
        child: SizedBox.square(
          dimension: QuietRoomMetrics.targetMin,
          child: Icon(Icons.info_outline, size: 20, color: t.inkMuted),
        ),
      ),
    );
  }
}
