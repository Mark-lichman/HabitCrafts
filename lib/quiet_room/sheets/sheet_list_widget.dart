// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The sheet list of Library > Lessons (plan 2026-12-26-two-trees-and-design-gaps, Task 4.1,
// #572, #573, D14, PIN-14). Library > Lessons is where a learner sees and manages sheets
// (docs/design/lessons-and-learning-tree.md, "Two trees, one design"):
//   * Each sheet with a lesson shows as one group: a header, then its lessons, then its
//     Studied switch. The Library builds the lesson rows and the switch; this file draws the
//     group around them.
//   * The header names the sheet. An own sheet reads its source file and the day it was
//     added, such as "number.pdf · today" ([sheetSourceLine]). Each page of one upload is
//     its own sheet with its own group and menu, and all its pages copy the upload's file
//     and day. So a page that shares its upload with another shown page adds its place in
//     the whole upload, such as "number.pdf · today · page 2" ([sheetPageNumbers]). A
//     course sheet has no file, so it reads its title.
//     The header ends with the sheet's menu ([sheetMenuKey]).
//   * The menu holds See on Goals, which opens the Goals tab. It holds no delete: delete
//     waits for its own plan (PIN-12).
//   * [SheetGoalsLink] is the page's link to the Goals tab.
//
// Add a sheet sits over the list at every count (`SheetJobsPanel`, sheet_job_widget.dart).
// The file reads no store and writes nothing.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_model.dart' show Lesson, LessonSheet;
import '/quiet_room/quiet_room_controls.dart' show QrQuietLink;
import '/quiet_room/tree/tree_labels.dart' show sheetBranchTitle;

/// The menu item that opens the Goals tab.
const String kSheetMenuGoalsLabel = 'See on Goals';

/// The tooltip of a sheet's menu button.
const String kSheetMenuTooltip = 'Sheet menu';

/// The page's link to the Goals tab.
const String kSheetListGoalsLink = 'See your goals';

/// The key of the page's link to the Goals tab.
const ValueKey<String> kSheetListGoalsLinkKey = ValueKey('library-goals-link');

/// The key of the group of the sheet [sheetId].
ValueKey<String> sheetGroupKey(String sheetId) =>
    ValueKey('library-sheet $sheetId');

/// The key of the header of the sheet [sheetId].
ValueKey<String> sheetHeaderKey(String sheetId) =>
    ValueKey('library-sheet-header $sheetId');

/// The key of the menu button of the sheet [sheetId].
ValueKey<String> sheetMenuKey(String sheetId) =>
    ValueKey('library-sheet-menu $sheetId');

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// The day [at] names, seen at [now], both on the local calendar: "today", "yesterday", a
/// date of this year such as "Dec 23", or an older date such as "Dec 23, 2025".
String sheetDateLabel(DateTime at, DateTime now) {
  final day = DateUtils.dateOnly(at.toLocal());
  final today = DateUtils.dateOnly(now.toLocal());
  if (day == today) return 'today';
  if (day == DateUtils.addDaysToDate(today, -1)) return 'yesterday';
  final date = '${_months[day.month - 1]} ${day.day}';
  return day.year == today.year ? date : '$date, ${day.year}';
}

/// The header line of [sheet], seen at [now] (PIN-14). An own sheet reads its source file and
/// the day it was added, "number.pdf · today". An upload that saved no file name reads its
/// title in the file's place, and one with no add time leaves the day out. A course sheet
/// reads its title ([sheetBranchTitle]). A [page] number ends the line, "number.pdf · today ·
/// page 2" ([sheetPageNumbers]).
String sheetSourceLine(LessonSheet sheet, DateTime now, {int? page}) {
  if (!sheet.own) return sheetBranchTitle(sheet);
  final added = sheet.addedAt;
  return [
    sheet.sourceName ?? sheetBranchTitle(sheet),
    if (added != null) sheetDateLabel(added, now),
    if (page != null) 'page $page',
  ].join(' · ');
}

/// The page number of each shown sheet of [sheets] that shares its upload with another shown
/// sheet, by sheet id. A shown sheet has a lesson. The number is the page's place among every
/// sheet of its upload in list order, from 1, shown or not, as `lessonPillLabelsOf` counts it
/// on the Little tree. The pages of one upload share its sheet skill
/// ([LessonSheet.sheetSkill]) and copy its source name and add time, so without the number
/// their headers read the same. A sheet shown alone in its upload, or with no sheet skill,
/// gets none.
Map<String, int> sheetPageNumbers(List<LessonSheet> sheets) {
  final pages = <String, List<LessonSheet>>{};
  for (final sheet in sheets) {
    final source = sheet.sheetSkill?.id;
    if (source != null) (pages[source] ??= []).add(sheet);
  }
  return {
    for (final all in pages.values)
      if (all.where((s) => s.lessons.isNotEmpty).length > 1)
        for (final (i, s) in all.indexed)
          if (s.lessons.isNotEmpty) s.id: i + 1,
  };
}

/// The sheets of Library > Lessons, one group per sheet with a lesson. See the file comment.
class SheetList extends StatelessWidget {
  const SheetList({
    super.key,
    required this.sheets,
    required this.now,
    required this.lessonRow,
    required this.studied,
    required this.onOpenGoals,
  });

  final List<LessonSheet> sheets;

  /// The time the headers name their day from.
  final DateTime now;

  /// Builds the row of one lesson of a sheet.
  final Widget Function(LessonSheet sheet, Lesson lesson) lessonRow;

  /// Builds the Studied switch of a sheet, or null when the sheet has none.
  final Widget? Function(LessonSheet sheet) studied;

  /// Opens the Goals tab: the menu's See on Goals.
  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final pages = sheetPageNumbers(sheets);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sheet in sheets)
          if (sheet.lessons.isNotEmpty)
            Column(
              key: sheetGroupKey(sheet.id),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(t, sheet, page: pages[sheet.id]),
                for (final lesson in sheet.lessons) lessonRow(sheet, lesson),
                if (studied(sheet) case final s?) s,
                const SizedBox(height: QuietRoomMetrics.space8),
              ],
            ),
      ],
    );
  }

  Widget _header(QuietRoomTokens t, LessonSheet sheet, {int? page}) => Padding(
        key: sheetHeaderKey(sheet.id),
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(
            child: Text(sheetSourceLine(sheet, now, page: page),
                style: qrText(t,
                    size: 13.5, weight: FontWeight.w600, color: t.inkStrong)),
          ),
          PopupMenuButton<VoidCallback>(
            key: sheetMenuKey(sheet.id),
            tooltip: kSheetMenuTooltip,
            icon: Icon(Icons.more_horiz, color: t.inkMuted),
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem<VoidCallback>(
                value: onOpenGoals,
                child: Text(kSheetMenuGoalsLabel,
                    style: qrText(t, size: 14, color: t.inkStrong)),
              ),
            ],
          ),
        ]),
      );
}

/// The page's link to the Goals tab.
class SheetGoalsLink extends StatelessWidget {
  const SheetGoalsLink({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: QrQuietLink(
            key: kSheetListGoalsLinkKey,
            label: kSheetListGoalsLink,
            onPressed: onPressed),
      );
}
