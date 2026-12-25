// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Library in Quiet Room. A rebuild rather than a re-skin, for a measured reason: the
// generated library_page_widget.dart is 1,042 lines that reference the theme FOUR times.
// Its colours are hardcoded, so swapping tokens underneath changes essentially nothing.
//
// 🚨 THERE IS NO ARTBOARD FOR THIS SCREEN. The canvas carries ClientDay / ClientNight for
// Today and the coach boards; Library, Progress and Profile were never drawn. So this
// applies the direction's RULES rather than copying a picture: canvas ground (a content
// screen is not the hero surface [§4.8]), surface cards with a hairline, no shadow at
// rest [§4.3], Fraunces for the page title and Schibsted Grotesk for everything else.
// If an artboard appears later, it wins over this.
//
// The Library is the study hub (plan 2026-12-19-navigation-and-journeys, Task 1, PIN-2). Its
// four chips, in order:
//   * Your tree ([YourTree], your_tree_widget.dart), the first view: one branch per sheet,
//     its lessons as pills, and each sheet's Studied switch with a preview line and a confirm
//     (plan 2026-12-16-lessons-and-learning-tree, Task 12, D13, D14). A lesson pill opens that
//     lesson's sheet lesson page. An account with no material sees the empty tree with Add a
//     sheet. Over the tree sits Practice tools ([kLibraryPracticeTools], plan
//     2026-12-19-navigation-and-journeys, Task 10, PIN-4, PIN-13): the Conjugation, Verb
//     pairs and Numbers and counters drills and the Discuss with Mari list. When a tool
//     returns, Your tree reads the record again.
//   * Lessons: every sheet lesson, the same lessons Your tree draws (`courseLessonSheets`), so
//     an account with sheets and no course lists them too (#564). A row opens that lesson's
//     sheet lesson page ([openSheetLessonPage], plan 2026-12-19-navigation-and-journeys,
//     Task 5, PIN-1). The Japanese vocabulary card and the link to the numbered lesson path
//     are gone (PIN-6).
//   * Search: the topic search ([QuietRoomTopicsWidget]), embedded with no back button. It
//     replaces the Library's old search box.
//   * Resources: the Firestore articles, ordered, each opening its detail page.
//
// The Library is the Library tab (plan 2026-12-06 design update, Task 1): it shows the shared
// Quiet Room nav bar ([QuietRoomNavBar]). nav.dart serves it at `libraryPage`.
//
// Your tree, the Lessons list and Search reload when a new course upload arrives while the
// Library is open ([LessonCatalog.changes], plan 2026-12-09-starter-tree, Task 1).
//
// That notifier does not change when a sheet becomes ready or a sheet read is retried. Your
// tree and Search are built again on each chip tap, so they read again then. The Lessons list
// is held by this screen, so a tap on the Lessons chip reads it again (`_showChip`). That tap
// is also how the learner retries a read that failed.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/quiet_room.dart';
import '/components/pages/library_detail_page/library_detail_page_widget.dart';
import '/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart'
    show QuietRoomDrillsWidget;
import '/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussListWidget, kDiscussWithMari;
import '/components/pages/quiet_room_mastery/topics_widget.dart'
    show QuietRoomTopicsWidget;
import '/quiet_room/course_source.dart' show CourseNoMaterial;
import '/quiet_room/lesson_catalog.dart';
import '/quiet_room/lessons/lesson_builder.dart' show courseLessonSheets;
import '/quiet_room/lessons/lesson_model.dart' show Lesson, LessonSheet;
import '/quiet_room/lessons/sheet_lesson_page.dart' show openSheetLessonPage;
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/tree/tree_panel_widget.dart' show lessonPillLabel;
import '/quiet_room/tree/your_tree_widget.dart'
    show YourTree, kYourTreeTitle, sheetBranchTitle;

class QuietRoomLibraryWidget extends StatefulWidget {
  const QuietRoomLibraryWidget({super.key, this.articles, this.loadSheets});

  /// The resources to show in place of the Firestore query. Tests only: a widget test
  /// cannot open Firestore. Null reads Firestore.
  @visibleForTesting
  final Stream<List<ArticlesRecord>>? articles;

  /// Reads the sheet lessons the Lessons chip lists. Null reads the course's lessons and
  /// the learner's ready sheets (`courseLessonSheets`), as Your tree does.
  @visibleForTesting
  final Future<List<LessonSheet>> Function()? loadSheets;

  static String routeName = 'quietRoomLibrary';
  static String routePath = '/quietRoomLibrary';

  @override
  State<QuietRoomLibraryWidget> createState() => _QuietRoomLibraryWidgetState();
}

/// The title of the Practice tools section on Your tree's view (PIN-4).
const String kLibraryPracticeToolsTitle = 'Practice tools';

/// The key of the Practice tools section.
const ValueKey<String> kLibraryPracticeToolsKey =
    ValueKey('library-practice-tools');

/// One Practice tool: its button's label, and the route and query it opens.
typedef LibraryPracticeTool = ({
  String label,
  String route,
  Map<String, String> params,
});

/// The Practice tools, in the order the section shows them: the Conjugation, Verb pairs and
/// Numbers and counters drills, then the Discuss with Mari list (PIN-4, PIN-13).
final List<LibraryPracticeTool> kLibraryPracticeTools = [
  (
    label: 'Conjugation',
    route: QuietRoomDrillsWidget.routeName,
    params: const {'mode': 'conjugation'},
  ),
  (
    label: 'Verb pairs',
    route: QuietRoomDrillsWidget.routeName,
    params: const {'mode': 'pairs'},
  ),
  (
    label: 'Numbers and counters',
    route: QuietRoomDrillsWidget.routeName,
    params: const {'mode': 'reference'},
  ),
  (
    label: kDiscussWithMari,
    route: DiscussListWidget.routeName,
    params: const {},
  ),
];

/// The share of the space under the chips that Practice tools may take. The rest stays
/// Your tree's, and the section scrolls inside its share on a short screen or a large text
/// scale.
const double kLibraryPracticeToolsMaxShare = 0.4;

/// The Library's chips, in the order the bar shows them.
enum LibraryChip { tree, lessons, search, resources }

/// The label of [chip].
String libraryChipLabel(LibraryChip chip) => switch (chip) {
      LibraryChip.tree => kYourTreeTitle,
      LibraryChip.lessons => 'Lessons',
      LibraryChip.search => 'Search',
      LibraryChip.resources => 'Resources',
    };

/// The key of [chip]'s button.
ValueKey<String> libraryChipKey(LibraryChip chip) => switch (chip) {
      LibraryChip.tree => kLibraryTreeTabKey,
      LibraryChip.lessons => kLibraryLessonsTabKey,
      LibraryChip.search => kLibrarySearchTabKey,
      LibraryChip.resources => kLibraryResourcesTabKey,
    };

/// The key of the Your tree chip.
const ValueKey<String> kLibraryTreeTabKey = ValueKey('library-tab-tree');

/// The key of the Lessons chip.
const ValueKey<String> kLibraryLessonsTabKey = ValueKey('library-tab-lessons');

/// The key of the Search chip.
const ValueKey<String> kLibrarySearchTabKey = ValueKey('library-tab-search');

/// The key of the Resources chip.
const ValueKey<String> kLibraryResourcesTabKey =
    ValueKey('library-tab-resources');

/// The key of the Lessons chip's row for the lesson [lessonId], such as `L02.1`.
ValueKey<String> libraryLessonRowKey(String lessonId) =>
    ValueKey('library-lesson-row $lessonId');

/// The Lessons chip's line when the account holds no lesson.
const String kLibraryLessonsEmpty = 'Nothing here yet.';

/// The Lessons chip's line when the lessons did not load (reported).
const String kLibraryLessonsNotLoaded =
    'Could not load your lessons. Check that you are signed in and online.';

/// The Resources chip's line when there is no article.
const String kLibraryResourcesEmpty = 'No resources yet.';

/// The reason the Library reports a lessons read that failed.
const String kLibraryLessonsReason = 'library: could not load the lessons';

/// "3 items · 12 min": the line under a Lessons row.
String libraryLessonLine(Lesson lesson) => [
      lesson.items.length == 1 ? '1 item' : '${lesson.items.length} items',
      '${lesson.shownMinutes} min',
    ].join(' · ');

class _QuietRoomLibraryWidgetState extends State<QuietRoomLibraryWidget> {
  LibraryChip _chip = LibraryChip.tree;

  // The sheet lessons of the Lessons chip. Null until the first read ends.
  List<LessonSheet>? _sheets;
  // True when the last read failed for a reason other than no material.
  bool _sheetsFailed = false;
  // Counts the reads, so a slow read that a newer one overtook changes nothing.
  int _sheetReads = 0;
  // Counts the Practice tools that returned. Your tree is keyed by it, so it reads the
  // record again after a drill.
  int _toolReturns = 0;

  @override
  void initState() {
    super.initState();
    _loadSheets();
    // A new course upload seen while the Library is open (plan 2026-12-09, Task 1).
    LessonCatalog.changes.addListener(_courseChanged);
  }

  @override
  void dispose() {
    LessonCatalog.changes.removeListener(_courseChanged);
    super.dispose();
  }

  /// Reloads the Lessons list, and rebuilds so Your tree and Search, keyed by the change
  /// count, read the new course.
  void _courseChanged() {
    if (mounted) setState(() {});
    _loadSheets();
  }

  /// Shows [chip]'s view. A tap on the Lessons chip also reads the lessons again, because a
  /// sheet approved or retried in Your tree does not change [LessonCatalog.changes]. The
  /// list on screen stays until that read ends.
  void _showChip(LibraryChip chip) {
    setState(() => _chip = chip);
    if (chip == LibraryChip.lessons) _loadSheets();
  }

  Future<void> _loadSheets() async {
    final read = ++_sheetReads;
    List<LessonSheet> sheets;
    var failed = false;
    try {
      sheets = await (widget.loadSheets ?? courseLessonSheets)();
    } on CourseNoMaterial {
      // quiet: no material is a state of the account, not a fault; the list is empty
      sheets = const [];
    } catch (e, s) {
      // One line that says so, not a broken screen. The failure is still reported (S4).
      reportCaught(e, s, reason: kLibraryLessonsReason);
      sheets = const [];
      failed = true;
    }
    if (!mounted || read != _sheetReads) return;
    setState(() {
      _sheets = sheets;
      _sheetsFailed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final changes = LessonCatalog.changes.value;
    return Scaffold(
      backgroundColor: t.canvas,
      bottomNavigationBar: const QuietRoomNavBar(current: QuietRoomTab.library),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Library',
                    style: GoogleFonts.fraunces(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 26 * -0.015,
                      height: 1.15,
                      color: t.inkStrong,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final c in LibraryChip.values) _chipButton(t, c),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
                child: switch (_chip) {
              // A new course upload gives a new key, so the tree reads the new course.
              LibraryChip.tree => _treeView(
                  t,
                  YourTree(
                      key: ValueKey('library-tree $changes $_toolReturns'))),
              LibraryChip.lessons => _lessons(t),
              LibraryChip.search => QuietRoomTopicsWidget(
                  key: ValueKey('library-search $changes'), showBack: false),
              LibraryChip.resources => _resources(t),
            }),
          ],
        ),
      ),
    );
  }

  Widget _chipButton(QuietRoomTokens t, LibraryChip chip) {
    final on = _chip == chip;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: libraryChipKey(chip),
        borderRadius: BorderRadius.circular(999),
        onTap: () => _showChip(chip),
        child: Container(
          decoration: BoxDecoration(
            color: on ? t.surfaceTinted : t.surface,
            border: Border.all(color: on ? t.brand600 : t.border, width: 1),
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          child: Text(libraryChipLabel(chip),
              style: GoogleFonts.schibstedGrotesk(
                fontSize: 13.5,
                fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                color: on ? t.brand600 : t.inkMuted,
              )),
        ),
      ),
    );
  }

  /// The first view: Practice tools over [tree]. The section takes at most
  /// [kLibraryPracticeToolsMaxShare] of the height and scrolls inside it.
  Widget _treeView(QuietRoomTokens t, Widget tree) => LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: box.maxHeight * kLibraryPracticeToolsMaxShare),
              child: SingleChildScrollView(child: _practiceTools(t)),
            ),
            Expanded(child: tree),
          ],
        ),
      );

  /// The Practice tools section: the three drills and the Discuss with Mari list.
  Widget _practiceTools(QuietRoomTokens t) => Padding(
        key: kLibraryPracticeToolsKey,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(kLibraryPracticeToolsTitle,
                style: GoogleFonts.schibstedGrotesk(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 11.5 * 0.04,
                    color: t.inkSubtle)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final tool in kLibraryPracticeTools) _toolButton(t, tool),
            ]),
          ],
        ),
      );

  Widget _toolButton(QuietRoomTokens t, LibraryPracticeTool tool) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openTool(tool),
          child: Container(
            constraints:
                const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border, width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(tool.label,
                style: GoogleFonts.schibstedGrotesk(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: t.inkStrong)),
          ),
        ),
      );

  /// Opens [tool], then has Your tree read the record again when it returns.
  Future<void> _openTool(LibraryPracticeTool tool) async {
    await context.pushNamed(tool.route, queryParameters: tool.params);
    if (mounted) setState(() => _toolReturns++);
  }

  Widget _lessons(QuietRoomTokens t) {
    final sheets = _sheets;
    if (sheets == null) return _spinner(t);
    if (_sheetsFailed) return _empty(t, kLibraryLessonsNotLoaded);
    final rows = [
      for (final sheet in sheets)
        for (final lesson in sheet.lessons) (sheet: sheet, lesson: lesson),
    ];
    if (rows.isEmpty) return _empty(t, kLibraryLessonsEmpty);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _row(
              t,
              key: libraryLessonRowKey(r.lesson.id),
              title: lessonPillLabel(r.lesson,
                  sheetTitle: sheetBranchTitle(r.sheet)),
              subtitle: libraryLessonLine(r.lesson),
              meta: r.sheet.own ? 'Your sheet' : null,
              onTap: () => openSheetLessonPage(context, r.lesson.id,
                  sheets: widget.loadSheets == null ? null : sheets),
            ),
          ),
      ],
    );
  }

  Widget _resources(QuietRoomTokens t) {
    return StreamBuilder<List<ArticlesRecord>>(
      stream: widget.articles ??
          queryArticlesRecord(queryBuilder: (q) => q.orderBy('order')),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return _spinner(t);
        final articles = snapshot.data!;
        if (articles.isEmpty) return _empty(t, kLibraryResourcesEmpty);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: articles
              .map((a) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _row(
                      t,
                      title: a.title.isEmpty ? a.pageTitle : a.title,
                      subtitle: a.description,
                      meta: a.videoLink.isNotEmpty ? 'Video' : null,
                      onTap: () => context.pushNamed(
                        LibraryDetailPageWidget.routeName,
                        queryParameters: {
                          'articleRef': serializeParam(
                              a.reference, ParamType.DocumentReference),
                        }.withoutNulls,
                      ),
                    ),
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _spinner(QuietRoomTokens t) => Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(t.inkSubtle)),
        ),
      );

  Widget _row(
    QuietRoomTokens t, {
    Key? key,
    required String title,
    String? subtitle,
    String? meta,
    VoidCallback? onTap,
  }) {
    final card = Container(
      key: onTap == null ? key : null,
      constraints: const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border, width: 1),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.isEmpty ? 'Untitled' : title,
                    style: GoogleFonts.schibstedGrotesk(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: t.inkStrong)),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.schibstedGrotesk(
                          fontSize: 12.5, height: 1.35, color: t.inkMuted)),
                ],
                if (meta != null) ...[
                  const SizedBox(height: 4),
                  Text(meta,
                      style: GoogleFonts.schibstedGrotesk(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 11.5 * 0.04,
                          color: t.inkSubtle)),
                ],
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right, size: 18, color: t.brand600),
        ],
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: card),
    );
  }

  Widget _empty(QuietRoomTokens t, String message) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(message,
              textAlign: TextAlign.center,
              style: GoogleFonts.schibstedGrotesk(
                  fontSize: 14, color: t.inkMuted)),
        ),
      );
}
