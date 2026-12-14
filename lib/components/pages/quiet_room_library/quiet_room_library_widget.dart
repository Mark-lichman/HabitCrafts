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
// The bundled Japanese vocabulary is surfaced here as a first-class entry, because a
// library that omits the only content actually shipped with the app is a library in name
// only. The card ([JapaneseLibraryCard]) opens the Japanese Review session
// (`openReviewSession`, plan 2026-11-02, Task 27, D20), not a fixed vocabulary lesson.
//
// The Sheets tab lists every Japanese word list and grammar lesson, each with its Studied
// toggle (`StudiedSheetsList`, plan 2026-11-30, Task 13, D10). A toggle says what it moved,
// and names the signed-in learner's goal words first: the list's default goal source is the
// shared one (`SharedGoalSource`, goal_source.dart, Task 26).
// The search box filters the sheets by title or item count line. A tap on a sheet outside
// its toggle opens that lesson's page.
//
// The Lessons tab holds a Lessons link to the lesson path (`LessonsPathWidget`, by its route
// name) and a row for each lesson the course has ([courseLessonNumbers], the same list the
// path shows). A row opens that lesson's page (`openLessonPageRoute`). On the phone no other
// signed-in screen reaches either (onboarding plan 2026-12-11, Task 22, issue #424).
//
// The Library is the Library tab (plan 2026-12-06 design update, Task 1): it shows the shared
// Quiet Room nav bar ([QuietRoomNavBar]). nav.dart serves it at `libraryPage`.
//
// The vocabulary card and the Sheets tab reload when a new course upload arrives while the
// Library is open ([LessonCatalog.changes], plan 2026-12-09-starter-tree, Task 1).

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/quiet_room.dart';
import '/components/pages/library_detail_page/library_detail_page_widget.dart';
import '/components/pages/quiet_room_mastery/lesson_page_widget.dart'
    show openLessonPageRoute;
import '/components/pages/quiet_room_mastery/lessons_path_widget.dart'
    show LessonsPathWidget, courseLessonNumbers, lessonTitlesOf;
import '/components/pages/quiet_room_mastery/review_page.dart'
    show openReviewSession;
import '/components/pages/quiet_room_mastery/studied_toggle.dart'
    show StudiedSheetsList;
import '/quiet_room/lesson_catalog.dart';
import '/quiet_room/lesson_label.dart';
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';

class QuietRoomLibraryWidget extends StatefulWidget {
  const QuietRoomLibraryWidget({super.key, this.lessons, this.articles});

  /// The lessons and the resources to show in place of the Firestore queries. Tests only: a
  /// widget test cannot open Firestore. Null reads Firestore.
  @visibleForTesting
  final Stream<List<LessonsRecord>>? lessons;
  @visibleForTesting
  final Stream<List<ArticlesRecord>>? articles;

  static String routeName = 'quietRoomLibrary';
  static String routePath = '/quietRoomLibrary';

  @override
  State<QuietRoomLibraryWidget> createState() => _QuietRoomLibraryWidgetState();
}

/// The key of the Lessons tab's link to the lesson path.
const ValueKey<String> kLibraryLessonsLinkKey =
    ValueKey('library-lessons-link');

/// The title and line of the Lessons tab's link to the lesson path.
const String kLibraryLessonsLinkTitle = 'Lessons';
const String kLibraryLessonsLinkLine = 'Every lesson in your course, in order';

/// The key of the Lessons tab's row of course lesson [lesson]: `library-lesson-30`.
ValueKey<String> libraryLessonRowKey(int lesson) =>
    ValueKey('library-lesson-$lesson');

class _QuietRoomLibraryWidgetState extends State<QuietRoomLibraryWidget> {
  int _tab = 0; // 0 lessons, 1 resources, 2 sheets
  String _query = '';
  JpLessonsDoc? _jp;

  /// The course's grammar file, for its grammar-only lessons and their titles. Empty until it
  /// loads, or when it fails to.
  Map<String, dynamic> _grammar = const {};

  @override
  void initState() {
    super.initState();
    _loadJp();
    // A new course upload seen while the Library is open (plan 2026-12-09, Task 1).
    LessonCatalog.changes.addListener(_loadJp);
  }

  @override
  void dispose() {
    LessonCatalog.changes.removeListener(_loadJp);
    super.dispose();
  }

  Future<void> _loadJp() async {
    try {
      final doc = await LessonCatalog.lessons();
      if (mounted) {
        setState(() => _jp = doc);
      }
    } catch (e, s) {
      // One absent card, not a broken screen. The failure is still reported (S4).
      reportCaught(e, s, reason: 'library: could not load the vocabulary card');
    }
    try {
      final grammar = (await LessonCatalog.grammar()).raw;
      if (mounted) setState(() => _grammar = grammar);
    } catch (e, s) {
      // The word lessons still list. The failure is still reported (S4).
      reportCaught(e, s, reason: 'library: could not load the grammar lessons');
    }
  }

  /// The course's lessons, the same list the lesson path shows ([courseLessonNumbers]).
  List<int> _courseLessons() {
    final jp = _jp;
    if (jp == null) return const [];
    return courseLessonNumbers(
      wordLessons: [
        for (final l in jp.lessons)
          if (l.items.isNotEmpty) l.lesson
      ],
      grammar: _grammar,
      missingLessons: jp.missingLessons,
    );
  }

  /// The lesson path, by its route name under the app's router, else as a plain page.
  Future<void> _openPath() async {
    if (GoRouter.maybeOf(context) != null) {
      await context.pushNamed(LessonsPathWidget.routeName);
    } else {
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const LessonsPathWidget()));
    }
  }

  bool _matches(String? a, String? b) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return (a ?? '').toLowerCase().contains(q) ||
        (b ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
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
                  _search(t),
                  const SizedBox(height: 14),
                  Row(children: [
                    _tabChip(t, 'Lessons', 0),
                    const SizedBox(width: 8),
                    _tabChip(t, 'Resources', 1),
                    const SizedBox(width: 8),
                    _tabChip(t, 'Sheets', 2),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
                child: switch (_tab) {
              0 => _lessons(t),
              1 => _resources(t),
              _ => StudiedSheetsList(query: _query),
            }),
          ],
        ),
      ),
    );
  }

  Widget _search(QuietRoomTokens t) => TextField(
        onChanged: (v) => setState(() => _query = v.trim()),
        style: GoogleFonts.schibstedGrotesk(fontSize: 15, color: t.ink),
        cursorColor: t.brand600,
        decoration: InputDecoration(
          hintText: 'Search',
          hintStyle:
              GoogleFonts.schibstedGrotesk(fontSize: 15, color: t.inkSubtle),
          prefixIcon: Icon(Icons.search, size: 20, color: t.inkMuted),
          filled: true,
          fillColor: t.surface,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: t.border, width: 1),
            borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(
                color: t.borderFocus, width: QuietRoomMetrics.strokeFocus),
            borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm),
          ),
        ),
      );

  Widget _tabChip(QuietRoomTokens t, String label, int value) {
    final on = _tab == value;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _tab = value),
        child: Container(
          decoration: BoxDecoration(
            color: on ? t.surfaceTinted : t.surface,
            border: Border.all(color: on ? t.brand600 : t.border, width: 1),
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          child: Text(label,
              style: GoogleFonts.schibstedGrotesk(
                fontSize: 13.5,
                fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                color: on ? t.brand600 : t.inkMuted,
              )),
        ),
      ),
    );
  }

  Widget _lessons(QuietRoomTokens t) {
    return StreamBuilder<List<LessonsRecord>>(
      stream: widget.lessons ??
          queryLessonsRecord(queryBuilder: (q) => q.orderBy('order')),
      builder: (context, snapshot) {
        final lessons = (snapshot.data ?? const <LessonsRecord>[])
            .where((l) => _matches(l.title, l.description))
            .toList();
        final titles = lessonTitlesOf(_grammar);
        String courseTitle(int n) =>
            [lessonLabel(n), if (titles[n] != null) titles[n]!].join('  ');
        String courseLine(int n) {
          final words = _jp?.lessonByNumber(n)?.items.length ?? 0;
          return words == 0
              ? 'No word sheet'
              : '$words ${words == 1 ? 'word' : 'words'}';
        }

        final courseLessons = [
          for (final n in _courseLessons())
            if (_matches(courseTitle(n), courseLine(n))) n
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            if (_jp != null &&
                _matches('Japanese vocabulary', 'Minna no Nihongo'))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _jpCard(t),
              ),
            // The lesson path and each course lesson's page (onboarding plan 2026-12-11,
            // Task 22): on the phone no other signed-in screen reaches them.
            if (_jp != null &&
                _matches(kLibraryLessonsLinkTitle, kLibraryLessonsLinkLine))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _row(
                  t,
                  key: kLibraryLessonsLinkKey,
                  title: kLibraryLessonsLinkTitle,
                  subtitle: kLibraryLessonsLinkLine,
                  onTap: _openPath,
                ),
              ),
            for (final n in courseLessons)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _row(
                  t,
                  key: libraryLessonRowKey(n),
                  title: courseTitle(n),
                  meta: courseLine(n),
                  onTap: () => openLessonPageRoute(context, n),
                ),
              ),
            if (!snapshot.hasData)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(t.inkSubtle)),
                  ),
                ),
              )
            else if (lessons.isEmpty && _jp == null && courseLessons.isEmpty)
              _empty(t, 'Nothing here yet.')
            else
              ...lessons.map((l) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _row(
                      t,
                      title: l.title,
                      subtitle: l.description,
                      meta: l.articles.isEmpty
                          ? null
                          : '${l.articles.length} '
                              '${l.articles.length == 1 ? 'article' : 'articles'}',
                      // A Firestore lesson is a group of articles with no course lesson
                      // number, so it has no lesson page. Its articles open from Resources.
                      onTap: null,
                    ),
                  )),
          ],
        );
      },
    );
  }

  Widget _resources(QuietRoomTokens t) {
    return StreamBuilder<List<ArticlesRecord>>(
      stream: widget.articles ??
          queryArticlesRecord(queryBuilder: (q) => q.orderBy('order')),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(t.inkSubtle)),
            ),
          );
        }
        final articles = snapshot.data!
            .where((a) => _matches(a.title, a.description))
            .toList();
        if (articles.isEmpty) {
          return _empty(t,
              _query.isEmpty ? 'No resources yet.' : 'Nothing matches that.');
        }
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

  /// The vocabulary that actually ships with the app.
  Widget _jpCard(QuietRoomTokens t) => JapaneseLibraryCard(
        course: _jp!.course,
        lessons: _jp!.lessons.length,
        words: _jp!.itemCount,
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
              style: GoogleFonts.schibstedGrotesk(
                  fontSize: 14, color: t.inkMuted)),
        ),
      );
}

/// The Library's Japanese vocabulary card: opens today's Japanese Review session.
class JapaneseLibraryCard extends StatelessWidget {
  const JapaneseLibraryCard(
      {super.key,
      required this.course,
      required this.lessons,
      required this.words});

  static const String title = 'Japanese vocabulary';

  final String course;
  final int lessons;
  final int words;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openReviewSession(context),
        child: Container(
          decoration: BoxDecoration(
            color: t.surfaceTinted,
            border: Border.all(color: t.border, width: 1),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: GoogleFonts.schibstedGrotesk(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                            color: t.inkStrong)),
                    const SizedBox(height: 4),
                    Text(
                      '$course · $lessons lessons · $words words',
                      style: GoogleFonts.schibstedGrotesk(
                          fontSize: 12.5, color: t.inkMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: t.brand600),
            ],
          ),
        ),
      ),
    );
  }
}
