// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The tree words and their "i" notes (plan 2026-12-19-navigation-and-journeys, Task 14, D8,
// PIN-8, D16, PIN-16, End state 10). Onboarding teaches no tree word, so a learner meets each
// one in place:
//   * water: a review of something the learner knows. Today's practice card reads "N to
//     water" with its plain word, reviews, beside it ([waterLine], [waterPlainWord]);
//   * plant: a new item from a lesson the learner started. The card reads "M to plant" with
//     its plain word, new items, beside it ([plantLine], [plantPlainWord]);
//   * the stages: the five names `stageName()` shows (lesson_end_widget.dart, plan 2 D21),
//     Seed to Full tree. `ItemStage` keeps its stored names. Today's Little tree card shows
//     them. The retired Library tree page showed them too.
// Each term has an "i" ([TreeTermInfoButton]). A tap opens a short note
// ([showTreeTermNote]) with a link to How your tree grows ([openTreeGuide],
// tree_guide_page.dart), the full reference.
//
// The first-run tip ([TreeTermsTip]) shows once on Today: it names the two words and the
// "i". [TonightPanel] (tonight_card.dart) writes [kTreeTipSeenMetaKey] to the study store
// when the tip shows, so the next Today shows none.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrCard, qrText, qrTitle;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_end_widget.dart' show stageIcon, stageName;
import 'learning_tree.dart' show ItemStage;
import 'tree_guide_page.dart'
    show kTreeGuideTitle, openTreeGuide, treeGuideStatus;

/// A tree word with an "i" note.
enum TreeTerm {
  /// "N to water": the reviews due today.
  water,

  /// "M to plant": the new items today.
  plant,

  /// The five stage names, Seed to Full tree.
  stages,
}

/// "5 to water".
String waterLine(int count) => '$count to water';

/// The plain word beside [waterLine]: "review" or "reviews".
String waterPlainWord(int count) => count == 1 ? 'review' : 'reviews';

/// "3 to plant".
String plantLine(int count) => '$count to plant';

/// The plain word beside [plantLine]: "new item" or "new items".
String plantPlainWord(int count) => count == 1 ? 'new item' : 'new items';

/// The title of [term]'s note.
String treeTermTitle(TreeTerm term) => switch (term) {
      TreeTerm.water => 'Water',
      TreeTerm.plant => 'Plant',
      TreeTerm.stages => 'Five stages',
    };

/// What a screen reader hears for [term]'s "i".
String treeTermInfoLabel(TreeTerm term) => switch (term) {
      TreeTerm.water => 'What water means',
      TreeTerm.plant => 'What plant means',
      TreeTerm.stages => 'What the tree stages mean',
    };

/// The lines of [term]'s note. [count] is the number the card shows beside water or plant,
/// or null where no number shows.
List<String> treeTermNote(TreeTerm term, {int? count}) => switch (term) {
      TreeTerm.water => [
          'Water is a review of something you know.',
          if (count != null)
            '"${waterLine(count)}" means $count ${waterPlainWord(count)} '
                '${count == 1 ? 'is' : 'are'} due today.',
          'Get a review right with no help and your tree grows.',
        ],
      TreeTerm.plant => [
          'Plant is a new item from a lesson you started.',
          if (count != null)
            '"${plantLine(count)}" means $count ${plantPlainWord(count)} today.',
          'A lesson plants its items. Daily practice plants a few each day.',
        ],
      TreeTerm.stages => [
          'Every word or pattern grows through five stages:',
          for (final s in ItemStage.values)
            '${stageName(s)}: ${treeGuideStatus(s)}.',
        ],
    };

/// The key of [term]'s "i".
ValueKey<String> treeTermInfoKey(TreeTerm term) =>
    ValueKey('tree-info ${term.name}');

/// The key of [term]'s open note.
ValueKey<String> treeTermNoteKey(TreeTerm term) =>
    ValueKey('tree-note ${term.name}');

/// The key of the note's link to How your tree grows.
const ValueKey<String> kTreeNoteGuideKey = ValueKey('tree-note-guide');

/// The key of the note's Close.
const ValueKey<String> kTreeNoteCloseKey = ValueKey('tree-note-close');

/// The note's Close.
const String kTreeNoteClose = 'Close';

/// Opens [term]'s note over [context]: its lines, a link to How your tree grows and Close.
/// The link closes the note, then opens the guide.
Future<void> showTreeTermNote(BuildContext context, TreeTerm term,
    {int? count}) async {
  final guide = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) {
      final t = QuietRoomTokens.of(sheet);
      return SafeArea(
        child: ListView(
          key: treeTermNoteKey(term),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          children: [
            Semantics(
              header: true,
              child: Text(treeTermTitle(term), style: qrTitle(t, size: 20)),
            ),
            const SizedBox(height: QuietRoomMetrics.space8),
            for (final line in treeTermNote(term, count: count))
              Padding(
                padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space4),
                child: Text(line, style: qrText(t, size: 14.5)),
              ),
            const SizedBox(height: QuietRoomMetrics.space8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: kTreeNoteGuideKey,
                onPressed: () => Navigator.of(sheet).pop(true),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(kTreeGuideTitle,
                      style: qrText(t,
                          size: 14, weight: FontWeight.w600, color: t.sage700)),
                  Icon(Icons.chevron_right, size: 18, color: t.sage700),
                ]),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: kTreeNoteCloseKey,
                onPressed: () => Navigator.of(sheet).pop(false),
                child: Text(kTreeNoteClose,
                    style: qrText(t,
                        size: 14, weight: FontWeight.w600, color: t.inkMuted)),
              ),
            ),
          ],
        ),
      );
    },
  );
  if (guide == true && context.mounted) await openTreeGuide(context);
}

/// The "i" beside a tree word: a tap opens [term]'s note ([showTreeTermNote]). [count] is the
/// number shown beside water or plant.
class TreeTermInfoButton extends StatelessWidget {
  const TreeTermInfoButton({super.key, required this.term, this.count});

  final TreeTerm term;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return IconButton(
      key: treeTermInfoKey(term),
      tooltip: treeTermInfoLabel(term),
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.info_outline, size: 18, color: t.inkMuted),
      onPressed: () => showTreeTermNote(context, term, count: count),
    );
  }
}

/// The study store flag set once the first-run tip has shown on Today.
const String kTreeTipSeenMetaKey = 'today.treeTipSeen';

/// The first-run tip's line.
const String kTreeTipLine =
    'New here? "To water" counts reviews of things you know, and "to plant" counts new items. '
    'Tap the "i" beside a tree word to read what it means.';

/// The first-run tip's dismiss.
const String kTreeTipGotIt = 'Got it';

/// The key of the first-run tip.
const ValueKey<String> kTreeTipKey = ValueKey('today-tree-tip');

/// The first-run tip on Today: one line about the tree words, and Got it, which calls
/// [onDismiss].
class TreeTermsTip extends StatelessWidget {
  const TreeTermsTip({super.key = kTreeTipKey, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return QrCard(
      color: t.sage100,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(stageIcon(ItemStage.leaves), size: 18, color: t.sage600),
        ),
        const SizedBox(width: QuietRoomMetrics.space8),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kTreeTipLine, style: qrText(t, size: 13.5)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('today-tree-tip-dismiss'),
                onPressed: onDismiss,
                child: Text(kTreeTipGotIt,
                    style: qrText(t,
                        size: 13, weight: FontWeight.w600, color: t.sage700)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
