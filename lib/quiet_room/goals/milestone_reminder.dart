// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Milestone reminders (plan 2026-11-30, Task 17; spec docs/learning-and-mastery-pathways.md,
// "Good goals", the check-in row): the day before a small goal's milestone, a reminder shows its
// key phrase. On the milestone day the app asks "Did it happen?". "Yes" opens "I did it"
// (self_assessment_widget.dart). "Not yet" puts the question away until the screen opens again.
//
// The reminder is a card in the app, not a phone notification: the plan leaves the push
// mechanism to the implementer, and a card works the same on the phone, on the web and offline.
// The two screens that open the daily lesson show it over the Tonight card: the Japanese home
// (quiet_room_japanese_widget.dart) and the signed-in Today (through `TonightPanel`,
// tonight_card.dart). Both already hold the learner's goals, so [milestoneRemindersOf] reads the
// same snapshot and loads nothing.
//
// A reminder is for a small goal that is active, not done, not locked by a gate, and serves an
// active big goal.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/flutter_flow/quiet_room.dart';
import 'goal_model.dart';
import 'goal_source.dart';
import 'self_assessment_widget.dart';

/// The question on the milestone day.
const String kDidItHappen = 'Did it happen?';

/// When a reminder shows.
enum ReminderKind {
  /// The day before the milestone: the key phrase.
  dayBefore,

  /// The milestone day: "Did it happen?".
  onTheDay,
}

/// One reminder for one small goal.
class MilestoneReminder {
  const MilestoneReminder({required this.skill, required this.kind});

  final SmallGoal skill;
  final ReminderKind kind;
}

/// The reminders in [goals] on local day [today]: one per active small goal, not done, not
/// locked by a gate ([openGates]), of an active big goal, whose milestone is tomorrow or today.
/// Milestone day first, then by id. Pure.
List<MilestoneReminder> milestoneRemindersOf(GoalSnapshot goals, int today) {
  final activeBig = {
    for (final b in goals.bigGoals)
      if (b.status == GoalStatus.active) b.id
  };
  final rows = [
    for (final s in goals.smallGoals)
      if (s.status == GoalStatus.active &&
          !s.isDone &&
          activeBig.contains(s.bigGoalId) &&
          openGates(s, goals.smallGoals).isEmpty)
        if (s.milestoneDay == today)
          MilestoneReminder(skill: s, kind: ReminderKind.onTheDay)
        else if (s.milestoneDay == today + 1)
          MilestoneReminder(skill: s, kind: ReminderKind.dayBefore)
  ]..sort((a, b) {
      final byDay = a.skill.milestoneDay.compareTo(b.skill.milestoneDay);
      return byDay != 0 ? byDay : a.skill.id.compareTo(b.skill.id);
    });
  return rows;
}

/// The words of [r], first line first.
List<String> reminderLines(MilestoneReminder r) {
  final phrase = r.skill.keyPhrase.trim();
  return switch (r.kind) {
    ReminderKind.dayBefore => [
        'Tomorrow is your milestone: ${r.skill.canDo}',
        if (phrase.isNotEmpty) 'Your key phrase: “$phrase”',
      ],
    ReminderKind.onTheDay => [kDidItHappen, r.skill.canDo],
  };
}

/// The reminder cards over the Tonight card. Draws nothing with no reminder.
class MilestoneReminderCard extends StatefulWidget {
  const MilestoneReminderCard({
    super.key,
    required this.reminders,
    this.goals,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.onClosed,
  });

  final List<MilestoneReminder> reminders;

  /// Called when "I did it" closes, so the screen can read the goals again.
  final Future<void> Function()? onClosed;

  /// Handed to "I did it". Null reads the app's goal source there.
  final GoalSource? goals;

  /// Handed to "I did it". Null uses the app's one shared store there.
  final JpStore? store;
  final ItemCatalog? catalog;
  final Clock clock;

  @override
  State<MilestoneReminderCard> createState() => _MilestoneReminderCardState();
}

class _MilestoneReminderCardState extends State<MilestoneReminderCard> {
  /// The small goals whose "Did it happen?" the learner put away.
  final _putAway = <String>{};

  Future<void> _yes(SmallGoal skill) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SelfAssessmentWidget(
        skillId: skill.id,
        goals: widget.goals,
        store: widget.store,
        catalog: widget.catalog,
        clock: widget.clock,
      ),
    ));
    if (mounted) await widget.onClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in widget.reminders)
        if (!_putAway.contains(r.skill.id)) r
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final t = QuietRoomTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in shown)
          Container(
            key: ValueKey('reminder-${r.skill.id}'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, line) in reminderLines(r).indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
                    child: Text(line,
                        style: i == 0
                            ? qrText(t,
                                size: 15,
                                weight: FontWeight.w600,
                                color: t.inkStrong)
                            : qrText(t, size: 14, color: t.ink)),
                  ),
                if (r.kind == ReminderKind.onTheDay) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 10, children: [
                    FilledButton(
                      key: ValueKey('reminder-yes-${r.skill.id}'),
                      onPressed: () => _yes(r.skill),
                      child: const Text('Yes'),
                    ),
                    OutlinedButton(
                      key: ValueKey('reminder-not-yet-${r.skill.id}'),
                      onPressed: () => setState(() => _putAway.add(r.skill.id)),
                      child: const Text('Not yet'),
                    ),
                  ]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
