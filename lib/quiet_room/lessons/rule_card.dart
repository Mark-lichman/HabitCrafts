// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The rule card of a lesson (plan 2026-12-16-lessons-and-learning-tree, Task 8, D7): a
// pattern and the line that explains it. A lesson shows it in its place among the tries, and
// keeps it one tap away on every try ([showRuleCards]). Opening it during a try voids that
// try's tick: the session logs the answer as help (`Attempt.lookedAtLesson`), which earns
// nothing and is never a miss.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '../../components/pages/quiet_room_grammar/jp_study_kit.dart'
    show qrText;
import 'lesson_model.dart';

/// The label of the button that opens the rule card during a try.
const String kRuleCardButton = 'Rule';

/// The heading of the rule card sheet.
const String kRuleCardTitle = 'The rule';

/// The note under the rule card when it was opened during a try.
const String kRuleCardVoidsTick = 'Opening the rule voids this try\'s tick.';

/// One rule: the pattern large, then its explain line.
class RuleCard extends StatelessWidget {
  const RuleCard({super.key, required this.rule});

  /// A try of kind [TryKind.ruleCard]: its prompt is the pattern, its answer the explain line.
  final LessonTry rule;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Container(
      key: ValueKey('rule-card ${rule.itemId}'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surfaceTinted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rule.prompt,
              style: qrText(t,
                  size: 20, weight: FontWeight.w600, color: t.inkStrong)),
          if (rule.answer.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(rule.answer, style: qrText(t, size: 15)),
          ],
        ],
      ),
    );
  }
}

/// Opens [rules] in a bottom sheet. [voids] adds the line that the try loses its tick.
Future<void> showRuleCards(BuildContext context, List<LessonTry> rules,
    {required bool voids}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final t = QuietRoomTokens.of(context);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              key: const ValueKey('rule-card-sheet'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kRuleCardTitle,
                    style: qrText(t,
                        size: 17, weight: FontWeight.w600, color: t.inkStrong)),
                if (voids) ...[
                  const SizedBox(height: 4),
                  Text(kRuleCardVoidsTick,
                      style: qrText(t, size: 13, color: t.inkMuted)),
                ],
                const SizedBox(height: 12),
                for (final r in rules) ...[
                  RuleCard(rule: r),
                  const SizedBox(height: 10),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('rule-card-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
