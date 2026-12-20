// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// What the dots mean (plan 2026-12-11-onboarding, Task 16, #321). The cards show a row of tick
// dots per format (progress_marks.dart, `FormatTickRow`), and the item page shows them in its
// format pills (tree/item_tree_widget.dart, `FormatTickDots`). A new learner could not tell
// what they meant. One text explains them, in two places:
//   * [ProgressDotsInfoCard]: the card on the first practice step of onboarding
//     (onboarding/first_day_step.dart), with an example row of dots;
//   * [ProgressDotsInfoButton]: the "i" beside the format pills on the item page
//     (item_detail_widget.dart passes it to the item tree). A tap opens the same text in a
//     dialog.
// The text is [kProgressDotsLines]: one dot is one right answer without help, each format
// fills at most one dot a day, and Learning ends when every dot fills. It restates the
// Learning rule in mastery_rule.dart and changes nothing in it.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrCard, qrText;
import '/components/pages/quiet_room_mastery/attempt.dart' show AttemptFormat;
import '/flutter_flow/quiet_room.dart';
import 'progress_marks.dart' show FormatTickRow;
import 'quiet_room_controls.dart';

/// The title over the dots text, and the "i" button's screen reader label.
const String kProgressDotsTitle = 'What the dots mean';

/// What the dots mean, one sentence a line.
const List<String> kProgressDotsLines = [
  'One dot is one right answer without help.',
  'Each format fills at most one dot a day.',
  'Learning ends when all the dots fill.',
];

/// The label that closes the dialog of the "i" button.
const String kProgressDotsCloseLabel = 'Got it';

/// The ticks of the example row on [ProgressDotsInfoCard]: one dot filled in two formats.
const Map<AttemptFormat, int> kProgressDotsExample = {
  AttemptFormat.pick: 1,
  AttemptFormat.write: 1,
};

/// The dots text: [kProgressDotsLines], one paragraph each.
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

/// The card that explains the dots: the title, an example row of dots and the text.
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

/// Opens the dots text in a dialog over [context].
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

/// The "i" beside a dots line. A tap opens the dots text ([showProgressDotsInfo]). It is at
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
