// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Quiet Room Today screen, built to the ClientDay / ClientNight artboards on the
// "HabitCrafts Coach Dashboard" canvas. Those two boards are structurally identical and
// differ only in colour, which is why this is one widget reading the theme rather than
// two screens.
//
// THE INVERSION [direction §4.7] is the load-bearing idea and the thing most likely to
// be "fixed" by someone who does not know it is deliberate: a habit that is DONE gives
// up its surface AND its border and recedes into the canvas. Only the habits that still
// want the person carry contrast, so the screen empties as the day succeeds. Do not give
// a completed card a fill, a tick badge, or a colour. That is the old behaviour and it
// made completion the loudest event on the screen.
//
// No deep-blue hero here either [§4.8]: at ~51 dL it would outshout the habit that still
// needs doing.
//
// The DAILY LESSON card ([DailyLessonCard]) is the Japanese home's Tonight card (TonightPanel,
// tonight_card.dart, plan 2026-11-30, Task 25): one card count and its parts with Start or
// Resume, which opens the Japanese Review session (`openReviewSession`, plan 2026-11-02, Task
// 27, D20); on a finished day "Done. Close the app." with what the lesson moved, and the Extra
// practice card. Signed in, nav.dart serves this screen, not the Japanese home, so the card is
// the signed-in learner's only view of the daily lesson. It never opens a fixed vocabulary
// lesson.
//
// Under the card sit the Japanese home's quiet links ([JapaneseQuietLinks], #265): the drills,
// the Discuss with Mari list and the Study record. nav.dart serves the Japanese home only
// signed out, so without them a signed-in user had no route to those screens. When a link's
// screen returns, the card reads the record again, as the Japanese home does. The card and
// the links also show while the habits load or after the habits fail to load.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '/backend/backend.dart';
import '/auth/firebase_auth/auth_util.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/quiet_room.dart';
import '/index.dart';
import '/components/pages/create_habit_page/create_habit_page_widget.dart';
import '/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart'
    show QuietRoomDrillsWidget;
import '/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussListWidget, kDiscussWithMari;
import '/components/pages/quiet_room_mastery/mastery_debug_widget.dart'
    show MasteryDebugWidget;
import '/components/pages/quiet_room_mastery/item_catalog.dart'
    show ItemCatalog;
import '/components/pages/quiet_room_mastery/jp_store.dart' show JpStore;
import '/components/pages/quiet_room_mastery/local_day.dart'
    show Clock, SystemClock;
import '/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightPanel, TonightPanelState;
import '/quiet_room/goals/goal_source.dart' show GoalSource, SharedGoalSource;
import 'streak.dart';

class QuietRoomTodayWidget extends StatefulWidget {
  const QuietRoomTodayWidget({
    super.key,
    this.habits,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.goals = const SharedGoalSource(),
  });

  /// The habits to show in place of the Firestore query. Tests only: a widget test cannot
  /// open Firestore. Null reads the signed-in user's open habits.
  @visibleForTesting
  final Stream<List<HabitsRecord>>? habits;

  /// The Japanese record the Daily lesson card reads. Null uses the app's shared store.
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals, for the Daily lesson card. The default reads the signed-in learner's
  /// goals.
  final GoalSource goals;

  static String routeName = 'quietRoomToday';
  static String routePath = '/quietRoomToday';

  @override
  State<QuietRoomTodayWidget> createState() => _QuietRoomTodayWidgetState();
}

/// Reads better at the call site than repeating the `any` everywhere.
extension on HabitsRecord {
  bool completedOn(DateTime day) => complete.any((d) => isSameDay(d, day));
}

class _QuietRoomTodayWidgetState extends State<QuietRoomTodayWidget> {
  /// Held in a field, not built inline. `queryHabitsRecord` returns a NEW stream on every
  /// call, so building it inside `build` resubscribed to Firestore on every setState.
  late Stream<List<HabitsRecord>> _habits;

  /// The Daily lesson card's panel, read again when a quiet link's screen returns.
  final _lesson = GlobalKey<TonightPanelState>();

  @override
  void initState() {
    super.initState();
    _habits = _habitsStream();
  }

  Stream<List<HabitsRecord>> _habitsStream() =>
      widget.habits ??
      queryHabitsRecord(
        queryBuilder: (h) => h
            .where('user', isEqualTo: currentUserReference)
            .where('is_finished', isEqualTo: false),
        // Bounded because `complete` grows by one timestamp per check-in forever, and
        // every snapshot re-reads the whole document.
        limit: 200,
      );

  void _retry() => setState(() => _habits = _habitsStream());

  /// A drill writes attempts, and the Study record's Import replaces them, so the done
  /// card's moved line reads them again when the link's screen returns.
  void _refreshLesson() => _lesson.currentState?.refresh();

  Widget _links() => JapaneseQuietLinks(onReturn: _refreshLesson);

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);

    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: StreamBuilder<List<HabitsRecord>>(
          stream: _habits,
          builder: (context, snapshot) {
            // The Daily lesson card and the quiet links do not depend on the habits, so
            // they show in every state. Offline the habits may never load, and the review
            // session and the links must still be reachable.
            if (snapshot.hasError) {
              return _shell(t, [
                _problem(t),
                _dailyLesson(),
                const SizedBox(height: 4),
                _links(),
              ]);
            }
            if (!snapshot.hasData) {
              return _shell(t, [
                _spinner(t),
                _dailyLesson(),
                const SizedBox(height: 4),
                _links(),
              ]);
            }

            final habits = snapshot.data!;
            final today = DateTime.now();
            final doneCount = habits.where((h) => h.completedOn(today)).length;

            return _shell(t, [
              _greeting(t, habits.length, doneCount, habits.length - doneCount),
              const SizedBox(height: 18),
              ...habits.map((h) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _habitCard(t, h, today),
                  )),
              _addHabit(t, first: habits.isEmpty),
              const SizedBox(height: 9),
              _dailyLesson(),
              const SizedBox(height: 4),
              _links(),
              const SizedBox(height: 14),
              _dayDots(t, habits),
              const SizedBox(height: 22),
            ]);
          },
        ),
      ),
    );
  }

  /// The Daily lesson card. Its key keeps the card's resolved launch when the habits arrive
  /// and the children around it change.
  Widget _dailyLesson() => DailyLessonCard(
        key: const ValueKey('daily-lesson'),
        store: widget.store,
        catalog: widget.catalog,
        clock: widget.clock,
        goals: widget.goals,
        panelKey: _lesson,
      );

  /// The frame every state shares: wordmark on top, nav pinned at the bottom.
  Widget _shell(QuietRoomTokens t, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _wordmark(t),
                      const SizedBox(height: 18),
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          ),
          _bottomNav(t),
        ],
      );

  Widget _spinner(QuietRoomTokens t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(t.inkSubtle),
            ),
          ),
        ),
      );

  /// 🚨 Say when the query failed. Without this the error left `hasData` false forever, so
  /// the screen showed a spinner that never resolved above a greeting counting zero habits,
  /// and offered to create the first habit of someone who already had some.
  Widget _problem(QuietRoomTokens t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your habits did not load.',
              style: GoogleFonts.fraunces(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: t.inkStrong,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Nothing has been lost. Check your connection and try again.',
              style: GoogleFonts.schibstedGrotesk(
                  fontSize: 13.5, color: t.inkMuted),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _retry,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, QuietRoomMetrics.targetMin),
                side: BorderSide(color: t.borderControl),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(QuietRoomMetrics.radiusSm),
                ),
              ),
              child: Text(
                'Try again',
                style: GoogleFonts.schibstedGrotesk(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _wordmark(QuietRoomTokens t) => Row(
        children: [
          // The wordmark text sits right beside it, so the image itself is decorative.
          ExcludeSemantics(
            child: Image.asset('assets/images/Habit_Craft_Logo_File-06.png',
                width: 30, height: 30, fit: BoxFit.contain),
          ),
          const SizedBox(width: 7),
          Text(
            'HabitCrafts',
            style: GoogleFonts.fraunces(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 14 * -0.005,
              color: t.inkMuted,
            ),
          ),
        ],
      );

  Widget _greeting(QuietRoomTokens t, int total, int done, int remaining) {
    final hour = DateTime.now().hour;
    final part = hour < 12 ? 'morning' : (hour < 18 ? 'afternoon' : 'evening');
    final name = (currentUserDisplayName).split(' ').first;
    final sub = total == 0
        ? 'Nothing set up yet.'
        : (remaining == 0
            ? "That's everything. Go enjoy your day."
            : '$remaining left today.');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? 'Good $part' : 'Good $part, $name',
                style: GoogleFonts.fraunces(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 26 * -0.015,
                  height: 1.15,
                  color: t.inkStrong,
                ),
              ),
              const SizedBox(height: 5),
              Text(sub,
                  style: GoogleFonts.schibstedGrotesk(
                      fontSize: 14, color: t.inkMuted)),
            ],
          ),
        ),
        const SizedBox(width: 14),
        if (total > 0)
          SizedBox(
            width: 54,
            height: 54,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(54, 54),
                  painter: _ArcPainter(
                    progress: total == 0 ? 0 : done / total,
                    track: t.canvasSunken,
                    fill: t.sage600,
                  ),
                ),
                Text('$done/$total',
                    style: GoogleFonts.fraunces(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: t.ink)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _habitCard(QuietRoomTokens t, HabitsRecord h, DateTime today) {
    final done = h.completedOn(today);
    final streak = streakFrom(h.complete, today: today);
    final gilded = streak >= 365;

    final when = [
      if (h.prompt.isNotEmpty) h.prompt,
      if (streak > 0) 'kept $streak ${streak == 1 ? 'day' : 'days'}',
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        // The inversion. A done habit takes the canvas and loses its edge.
        color: done ? t.doneSurface : t.surface,
        border: Border.all(color: done ? t.doneBorder : t.border, width: 1),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        h.behavior,
                        style: GoogleFonts.schibstedGrotesk(
                          fontSize: 15.5,
                          height: 1.3,
                          letterSpacing: 15.5 * -0.005,
                          fontWeight: done ? FontWeight.w500 : FontWeight.w600,
                          color: done ? t.doneInk : t.inkStrong,
                        ),
                      ),
                    ),
                    if (gilded) ...[
                      const SizedBox(width: 7),
                      // Gold is not decoration: it is what long-kept things earn. [§4.6]
                      CustomPaint(
                          size: const Size(13, 13),
                          painter: _GildPainter(t.gold700)),
                    ],
                  ],
                ),
                if (when.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(when,
                      style: GoogleFonts.schibstedGrotesk(
                          fontSize: 12.5, color: t.inkMuted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 13),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? Colors.transparent : t.surface,
              border: Border.all(
                color: done ? t.sage600 : t.borderControl,
                width: done ? 1.5 : 2.5,
              ),
            ),
            child: done
                ? Center(
                    child: CustomPaint(
                        size: const Size(17, 17),
                        painter: _CheckPainter(t.sage600)))
                : null,
          ),
        ],
      ),
    );
  }

  /// Creating a habit. The ClientDay artboard has no such control because it depicts a
  /// COACHED client whose habits are proposed for them; this app's users make their own,
  /// so the screen needs one and the artboard cannot be followed literally here.
  ///
  /// Two weights on purpose. With no habits yet, creating one IS the thing that wants the
  /// person, so it takes the loud treatment. Once habits exist they are the subject of the
  /// screen, and a permanent saturated button beside them would be a second loud object,
  /// which [direction §1] vetoes. It drops back to a hairline row at the end of the list.
  Widget _addHabit(QuietRoomTokens t, {required bool first}) {
    void open() => context.pushNamed(CreateHabitPageWidget.routeName);

    if (first) {
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: SizedBox(
          width: double.infinity,
          height: QuietRoomMetrics.targetMin,
          child: ElevatedButton.icon(
            onPressed: open,
            icon: Icon(Icons.add, size: 20, color: t.onBrand),
            label: Text('Add your first habit',
                style: GoogleFonts.schibstedGrotesk(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.onBrand)),
            style: ElevatedButton.styleFrom(
              backgroundColor: t.brand600,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(QuietRoomMetrics.radiusMd)),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: open,
        child: Container(
          constraints:
              const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
          decoration: BoxDecoration(
            border: Border.all(color: t.border, width: 1),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
          child: Row(
            children: [
              Icon(Icons.add, size: 19, color: t.inkMuted),
              const SizedBox(width: 11),
              Text('Add a habit',
                  style: GoogleFonts.schibstedGrotesk(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: t.inkMuted)),
            ],
          ),
        ),
      ),
    );
  }

  /// Fourteen days, from real check-in history. A day counts as kept when any habit was
  /// completed on it. Missed days are drawn small and faint on purpose: a miss is not a
  /// verdict. [§7.5]
  Widget _dayDots(QuietRoomTokens t, List<HabitsRecord> habits) {
    final days = recentDays(
      habits.expand((h) => h.complete),
      today: DateTime.now(),
    );
    final kept = days.where((k) => k).length;

    return Row(
      children: [
        ...days.map((k) => Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Container(
                width: k ? 9 : 5,
                height: k ? 9 : 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: k ? t.sage600 : t.border,
                ),
              ),
            )),
        const SizedBox(width: 6),
        Text('$kept of 14 days kept',
            style: GoogleFonts.schibstedGrotesk(
                fontSize: 12.5, color: t.inkMuted)),
      ],
    );
  }

  Widget _bottomNav(QuietRoomTokens t) => Container(
        height: 64,
        decoration: BoxDecoration(
          color: t.surface,
          border: Border(top: BorderSide(color: t.border, width: 1)),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(t, Icons.home_outlined, 'Today', true, null),
                _navItem(t, Icons.menu_book_outlined, 'Library', false,
                    LibraryPageWidget.routeName),
                _navItem(t, Icons.bar_chart_outlined, 'Progress', false,
                    ProgressPageWidget.routeName),
                _navItem(t, Icons.person_outline, 'You', false,
                    ProfilePageWidget.routeName),
              ],
            ),
          ),
        ),
      );

  Widget _navItem(QuietRoomTokens t, IconData icon, String label, bool active,
      String? route) {
    final c = active ? t.ink : t.inkMuted;
    return Semantics(
      selected: active,
      child: InkWell(
        onTap: active || route == null ? null : () => context.pushNamed(route),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: c),
              const SizedBox(height: 3),
              Text(label,
                  style: GoogleFonts.schibstedGrotesk(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: c)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 270-degree progress arc from the artboard: open at the bottom, round caps.
class _ArcPainter extends CustomPainter {
  _ArcPainter(
      {required this.progress, required this.track, required this.fill});

  final double progress;
  final Color track;
  final Color fill;

  static const _start = 2.3561944901923448; // 135 degrees
  static const _sweep = 4.71238898038469; // 270 degrees

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * (5 / 72);
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, _start, _sweep, false, base);
    if (progress > 0) {
      canvas.drawArc(rect, _start, _sweep * progress.clamp(0.0, 1.0), false,
          base..color = fill);
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress || old.track != track || old.fill != fill;
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 20;
    final p = Path()
      ..moveTo(4 * s, 10.5 * s)
      ..lineTo(8 * s, 14.5 * s)
      ..lineTo(16 * s, 5.5 * s);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.color != color;
}

class _GildPainter extends CustomPainter {
  _GildPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 16;
    final c = Offset(8 * s, 8 * s);
    canvas.drawCircle(
      c,
      6 * s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..color = color,
    );
    canvas.drawCircle(c, 2.4 * s, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_GildPainter old) => old.color != color;
}

/// The DAILY LESSON card: the Tonight card the Japanese home shows (tonight_card.dart, Task
/// 25), under its own label and title. One card count and its parts with Start or Resume,
/// which opens today's Japanese Review session; on a finished day "Done. Close the app." with
/// what the lesson moved, and the Extra practice card.
class DailyLessonCard extends StatelessWidget {
  const DailyLessonCard({
    super.key,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.goals = const SharedGoalSource(),
    this.panelKey,
  });

  static const String label = 'DAILY LESSON';
  static const String title = 'Japanese review';

  /// The Japanese record. Null uses the app's shared store and the shipped catalog.
  final JpStore? store;
  final ItemCatalog? catalog;
  final Clock clock;

  /// The learner's goals, as on the Japanese home.
  final GoalSource goals;

  /// The panel's key, so the screen can call [TonightPanelState.refresh].
  final GlobalKey<TonightPanelState>? panelKey;

  @override
  Widget build(BuildContext context) => TonightPanel(
        key: panelKey,
        store: store,
        catalog: catalog,
        clock: clock,
        goals: goals,
        label: label,
        title: title,
      );
}

/// The Japanese home's quiet links for the signed-in Today (#265): the Conjugation, Verb pairs
/// and Numbers and counters drills, the Discuss with Mari list and the Study record, as plain
/// text links under the Daily lesson card in every habits state (loading, failed or loaded). The
/// home's Sign in to sync link stays off: this screen is signed in already.
class JapaneseQuietLinks extends StatelessWidget {
  const JapaneseQuietLinks({super.key, this.onReturn});

  /// Runs when a link's screen returns, as the Japanese home reads Today again then.
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    Widget link(String label, String route,
            [Map<String, dynamic> params = const {}]) =>
        TextButton(
          onPressed: () async {
            await context.pushNamed(route, queryParameters: params);
            if (!context.mounted) return;
            onReturn?.call();
          },
          child: Text(label,
              style: GoogleFonts.schibstedGrotesk(
                  fontSize: 12.5, color: t.inkSubtle)),
        );
    return Center(
      child: Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
        link('Conjugation', QuietRoomDrillsWidget.routeName,
            {'mode': 'conjugation'}),
        link('Verb pairs', QuietRoomDrillsWidget.routeName, {'mode': 'pairs'}),
        link('Numbers and counters', QuietRoomDrillsWidget.routeName,
            {'mode': 'reference'}),
        link(kDiscussWithMari, DiscussListWidget.routeName),
        link('Study record', MasteryDebugWidget.routeName),
      ]),
    );
  }
}
