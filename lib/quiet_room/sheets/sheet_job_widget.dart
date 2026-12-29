// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The upload screen and the job view of a learner's own study sheet (plan
// 2026-12-16-sheet-upload-and-extraction, Task 3, D12, PIN-12). [openSheetUpload] opens the
// screen. Onboarding's "Add your study sheet" (onboarding/material_step.dart) opens it while
// `kSheetUploadReady` is true. So does Add a sheet ([openAddSheet], plan 2026-12-26, Task
// 3.1, #638) on the Library's Lessons view ([SheetJobsPanel]) and on a goal's Little tree
// (goals/goal_tree_widget.dart). Add a sheet asks which goal first, and a goal gap's Add a
// sheet for this goal skips the picker. The picked goal is saved on the material, and the
// goal offer after Looks right starts with it chosen (PIN-3).
//
// The screen asks for a PDF or pictures, uploads them, adds the `sheet` material, and then
// shows the job from the material's `status` (sheet_upload.dart):
// - extracting: the sheet is being read.
// - review: the sheet is read and waits for the learner's check. Check your sheet opens the
//   review screen (sheet_review_widget.dart, Task 4).
// - failed: the sheet could not be read, with why, and Try again.
// - ready: the sheet is in the learner's lessons.
// A sheet still extracting past the function's timeout shows as failed, with the same Try
// again ([SheetJob.stage]). When the extraction cut the upload at the page cap, the view says
// which pages it read. Every line uses plain words.

import 'dart:async';

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source_firebase.dart'
    show kSheetReadTimeout, signedInUid;
import '/quiet_room/goals/goal_source.dart' show GoalSource;
import '/quiet_room/onboarding/material_step.dart'
    show kSheetUploadReady, showNextUpdateSheet;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/sheets/goal_linking_widget.dart' show pickSheetGoal;
import '/quiet_room/sheets/sheet_review_widget.dart';
import '/quiet_room/sheets/sheet_upload.dart';

/// The upload screen's words.
const String kSheetUploadTitle = 'Add your study sheet';
const String kSheetUploadLine =
    'Pick a PDF or pictures of your sheet. We read up to $kSheetPageCap pages.';
const String kSheetPickLabel = 'Pick a PDF or pictures';
const String kSheetUploadingLine = 'Uploading your sheet…';
const String kSheetUploadFailedLine =
    'The sheet did not upload. Check the connection and try again.';
const String kSheetDoneLabel = 'Done';

/// The job view's words, one line per stage.
const String kSheetStartingLine = 'Starting to read your sheet…';
const String kSheetExtractingLine =
    'Reading your sheet. This takes a minute or two, and you can leave this page.';
const String kSheetReviewLine =
    'Your sheet is read. Check what we found before it joins your practice.';
const String kSheetReadyLine = 'Your sheet is in your lessons.';
const String kSheetFailedLine = 'We could not read this sheet.';
const String kSheetTimedOutLine =
    'Reading this sheet took too long and stopped.';
const String kSheetCapLine =
    'You have added the most sheets for this month. Try again next month.';
const String kSheetNoPagesLine =
    'We could not open its pages. A PDF or clear pictures work best.';
const String kSheetTryAgainLabel = 'Try again';
const String kSheetRetryFailedLine =
    'That did not start. Check the connection and try again.';

/// The reasons a failure carries to the crash reporter.
const String kSheetUploadFailedReason = 'sheet upload';
const String kSheetRetryFailedReason = 'sheet retry';

/// The line that names the pages the extraction read when it cut the upload at [read].
String sheetPagesReadLine(int read) => read == 1
    ? 'We read page 1 only. A sheet can have up to $kSheetPageCap pages, so the rest were left out.'
    : 'We read pages 1 to $read. A sheet can have up to $kSheetPageCap pages, so the rest were left out.';

/// The id of the sheet an upload screen added, read after the screen closes.
class SheetUploadResult {
  String? sheetId;
}

/// Opens the upload screen over [context]. Completes with the id of the sheet it added, or
/// null when the learner closed it before a sheet was added. [pickedGoalId] is the goal the
/// learner picked at Add a sheet, saved on the material ([SheetUploader.addForGoal]).
Future<String?> openSheetUpload(BuildContext context,
    {required SheetUploader uploader,
    SheetReviewer? reviewer,
    String? pickedGoalId}) async {
  final result = SheetUploadResult();
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => SheetUploadPage(
        uploader: uploader,
        result: result,
        reviewer: reviewer,
        pickedGoalId: pickedGoalId),
  ));
  return result.sheetId;
}

/// Add a sheet (plan 2026-12-26, Task 3.1, #638, PIN-3). With no [goalId] it first asks
/// which goal the sheet is for ([pickSheetGoal]), and a goal gap passes its own [goalId], so
/// it skips the picker. Then it opens the upload with that goal. Back on the picker opens
/// nothing. While [uploadReady] is false, or with no uploader and no signed-in account, it
/// opens the next-update sheet ([showNextUpdateSheet]) in place of the picker and the upload.
/// [goals] feeds the picker, and null reads the app's shared goal source.
Future<void> openAddSheet(
  BuildContext context, {
  String? goalId,
  GoalSource? goals,
  SheetUploader? uploader,
  SheetReviewer? reviewer,
  bool uploadReady = kSheetUploadReady,
}) async {
  final uid = signedInUid();
  final up = !uploadReady
      ? null
      : uploader ?? (uid == null ? null : SheetUploader.firebase(uid));
  if (up == null) {
    await showNextUpdateSheet(context, offerSample: false);
    return;
  }
  var picked = goalId;
  if (picked == null) {
    final pick = await pickSheetGoal(context, goals: goals);
    if (pick == null || !context.mounted) return;
    picked = pick.goalId;
  }
  await openSheetUpload(context,
      uploader: up, reviewer: reviewer, pickedGoalId: picked);
}

/// The upload screen: pick, upload, then the job view.
class SheetUploadPage extends StatefulWidget {
  const SheetUploadPage(
      {super.key,
      required this.uploader,
      this.result,
      this.reviewer,
      this.pickedGoalId});

  /// The review the job view opens. Null uses the uploader's account on Firebase.
  final SheetReviewer? reviewer;

  /// The goal picked at Add a sheet, saved on the material. Null saves none.
  final String? pickedGoalId;

  final SheetUploader uploader;

  /// Takes the added sheet's id, so the opener learns it however the screen closes.
  final SheetUploadResult? result;

  @override
  State<SheetUploadPage> createState() => _SheetUploadPageState();
}

class _SheetUploadPageState extends State<SheetUploadPage> {
  bool _busy = false;
  String? _problem;
  String? _sheetId;

  Future<void> _pickAndUpload() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    String? id;
    try {
      final files = await widget.uploader.pick();
      if (files != null) {
        problem = sheetFilesProblem(files);
        if (problem == null) {
          id = await widget.uploader.upload(files);
          await widget.uploader.addForGoal(id, widget.pickedGoalId,
              sourceName: files.first.name);
        }
      }
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetUploadFailedReason);
      problem = kSheetUploadFailedLine;
      id = null;
    }
    if (id != null) widget.result?.sheetId = id;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
      _sheetId = id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final id = _sheetId;
    // Back waits for an upload in flight, so the opener reads the id of the sheet it adds.
    return PopScope(
        canPop: !_busy,
        child: Scaffold(
          backgroundColor: t.canvas,
          appBar: AppBar(
            backgroundColor: t.canvas,
            foregroundColor: t.ink,
            elevation: 0,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
                  child: Padding(
                    padding: const EdgeInsets.all(QuietRoomMetrics.gutter),
                    child: Column(
                      key: const ValueKey('sheet-upload'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const QrHeading(kSheetUploadTitle),
                        const SizedBox(height: QuietRoomMetrics.space16),
                        if (id == null) ..._pickPart(t) else ..._jobPart(id),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ));
  }

  List<Widget> _pickPart(QuietRoomTokens t) => [
        Text(kSheetUploadLine, style: qrText(t, size: 15)),
        const SizedBox(height: QuietRoomMetrics.space24),
        if (_busy) ...[
          Text(kSheetUploadingLine, style: qrText(t, color: t.inkMuted)),
          const SizedBox(height: QuietRoomMetrics.space12),
        ],
        QrPrimaryButton(
          label: kSheetPickLabel,
          onPressed: _busy ? null : _pickAndUpload,
        ),
        if (_problem != null) ...[
          const SizedBox(height: QuietRoomMetrics.space12),
          Text(_problem!, style: qrText(t, color: t.clay600)),
        ],
      ];

  List<Widget> _jobPart(String id) => [
        SheetJobView(
            uploader: widget.uploader, sheetId: id, reviewer: widget.reviewer),
        const SizedBox(height: QuietRoomMetrics.space24),
        QrSecondaryButton(
          label: kSheetDoneLabel,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ];
}

/// The job of the sheet [sheetId]: its stage from the material's `status`, the pages read
/// when the upload was cut, and Try again when it failed or timed out.
class SheetJobView extends StatefulWidget {
  const SheetJobView(
      {super.key,
      required this.uploader,
      required this.sheetId,
      this.reviewer});

  final SheetUploader uploader;
  final String sheetId;

  /// Opens the review at [kCheckSheetLabel]. Null uses the uploader's account on Firebase.
  final SheetReviewer? reviewer;

  @override
  State<SheetJobView> createState() => _SheetJobViewState();
}

class _SheetJobViewState extends State<SheetJobView> {
  late Stream<SheetJob?> _jobs;
  Timer? _deadline;
  bool _retrying = false;
  bool _retryFailed = false;

  @override
  void initState() {
    super.initState();
    _jobs = widget.uploader.watch(widget.sheetId);
  }

  @override
  void didUpdateWidget(SheetJobView old) {
    super.didUpdateWidget(old);
    if (old.sheetId != widget.sheetId || old.uploader != widget.uploader) {
      _jobs = widget.uploader.watch(widget.sheetId);
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    super.dispose();
  }

  /// Rebuilds once [job]'s deadline passes, so a run that stops without a word turns into
  /// a failure on screen with no new snapshot.
  void _watchDeadline(SheetJob? job, DateTime now) {
    _deadline?.cancel();
    _deadline = null;
    final end = job?.deadline;
    if (job == null || job.status != SheetStage.extracting || end == null) {
      return;
    }
    if (!now.isAfter(end)) {
      _deadline = Timer(end.difference(now) + const Duration(seconds: 1), () {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() {
      _retrying = true;
      _retryFailed = false;
    });
    var failed = false;
    try {
      await widget.uploader.retry(widget.sheetId);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetRetryFailedReason);
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _retryFailed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return StreamBuilder<SheetJob?>(
      stream: _jobs,
      builder: (context, snap) {
        final job = snap.data;
        final now = widget.uploader.now();
        _watchDeadline(job, now);
        final children = <Widget>[];
        if (job == null) {
          children.add(Text(kSheetStartingLine,
              style: qrText(t, size: 15, color: t.inkMuted)));
          // A retry that deleted the material and then failed to add it leaves no material.
          // Try again stays, and a second retry adds it once more.
          if (_retryFailed) children.addAll(_tryAgain());
        } else {
          final stage = job.stage(now);
          children
              .add(Text(_line(job, now, stage), style: qrText(t, size: 15)));
          if (stage == SheetStage.failed) {
            final why = _failureLine(job, now);
            if (why != null) {
              children.addAll([
                const SizedBox(height: QuietRoomMetrics.space8),
                Text(why, style: qrText(t, color: t.inkMuted)),
              ]);
            }
          }
          final read = job.pagesRead;
          if (read != null) {
            children.addAll([
              const SizedBox(height: QuietRoomMetrics.space8),
              Text(sheetPagesReadLine(read),
                  key: const ValueKey('sheet-pages-read'),
                  style: qrText(t, color: t.inkMuted)),
            ]);
          }
          if (stage == SheetStage.failed) children.addAll(_tryAgain());
          if (stage == SheetStage.review) {
            children.addAll([
              const SizedBox(height: QuietRoomMetrics.space16),
              QrPrimaryButton(
                key: ValueKey('sheet-check ${widget.sheetId}'),
                label: kCheckSheetLabel,
                onPressed: () => unawaited(openSheetReview(context,
                    reviewer: widget.reviewer ??
                        SheetReviewer.firebase(widget.uploader.uid),
                    sheetId: widget.sheetId)),
              ),
            ]);
          }
        }
        if (_retryFailed) {
          children.addAll([
            const SizedBox(height: QuietRoomMetrics.space12),
            Text(kSheetRetryFailedLine, style: qrText(t, color: t.clay600)),
          ]);
        }
        return Column(
          key: ValueKey('sheet-job-${widget.sheetId}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }

  /// The Try again button, held while a retry runs.
  List<Widget> _tryAgain() => [
        const SizedBox(height: QuietRoomMetrics.space16),
        QrPrimaryButton(
          label: kSheetTryAgainLabel,
          onPressed: _retrying ? null : _retry,
        ),
      ];

  String _line(SheetJob job, DateTime now, SheetStage stage) => switch (stage) {
        SheetStage.extracting => kSheetExtractingLine,
        SheetStage.review => kSheetReviewLine,
        SheetStage.ready => kSheetReadyLine,
        SheetStage.failed =>
          job.timedOut(now) ? kSheetTimedOutLine : kSheetFailedLine,
      };

  /// Why a failed sheet failed, when the learner can act on it.
  String? _failureLine(SheetJob job, DateTime now) {
    if (job.timedOut(now)) return null;
    return switch (job.failure) {
      'cap' => kSheetCapLine,
      'no-pages' => kSheetNoPagesLine,
      _ => null,
    };
  }
}

/// Add a sheet's button.
const String kAddASheet = 'Add a sheet';

/// The button on a goal gap: Add a sheet, for that goal. It skips the goal picker.
const String kGapAddSheet = 'Add a sheet for this goal';

/// The line on a goal gap: a skill with no sheet.
const String kGapLine = 'No sheet for this goal yet.';

/// The row of a sheet that waits for the learner's check, and its button.
const String kSheetWaitingLine =
    'A sheet is read and waits for your check. It joins your lessons after Looks right.';
const String kSheetWaitingCheck = 'Check it';

/// The reason a failed read of the sheet jobs carries to the crash reporter.
const String kSheetJobsReadReason =
    'while loading the sheets that wait for a check';

/// The sheet jobs of the account (plan 2026-12-26, Task 3.1): Add a sheet, then a row for
/// each sheet that waits for the learner's check, and a row for each sheet the extraction
/// could not read. The Library's Lessons view shows it over the lessons. It moved here from
/// the retired Library tree page.
/// * Add a sheet asks which goal first ([openAddSheet]).
/// * While upload is on, a waiting row's Check it opens the review (sheet_review_widget.dart).
///   After Looks right the goal offer opens, and the panel reads the jobs again.
/// * While upload is on, a failed row shows the job view's failed line and Try again (#565).
///   Try again starts the extraction once more ([SheetUploader.retry]). A retry that does not
///   start keeps the row and says so.
/// After each of these, [onChanged] runs, so the host reads its lessons again.
class SheetJobsPanel extends StatefulWidget {
  const SheetJobsPanel({
    super.key,
    this.goals,
    this.uploader,
    this.reviewer,
    this.uploadReady = kSheetUploadReady,
    this.waitingTimeout = kSheetReadTimeout,
    this.onChanged,
  });

  /// Feeds the goal picker and the goal offer. Null reads the app's shared goal source.
  final GoalSource? goals;

  /// The upload Add a sheet opens. Null uses the signed-in account on Firebase.
  final SheetUploader? uploader;

  /// Reads the waiting and failed sheets, and opens a review. Null uses the signed-in
  /// account on Firebase.
  final SheetReviewer? reviewer;

  /// Whether Add a sheet opens the upload: `kSheetUploadReady`. Tests pass their own.
  final bool uploadReady;

  /// How long the read of the waiting and failed sheets may take before the panel shows
  /// without them: [kSheetReadTimeout].
  final Duration waitingTimeout;

  /// Runs after an upload, a review or a retry.
  final VoidCallback? onChanged;

  @override
  State<SheetJobsPanel> createState() => _SheetJobsPanelState();
}

class _SheetJobsPanelState extends State<SheetJobsPanel> {
  List<String> _waiting = const [];
  List<String> _failed = const [];

  /// The failed sheets whose Try again runs, so their button is off.
  final Set<String> _retrying = {};

  /// The failed sheets whose last Try again did not start.
  final Set<String> _retryFailed = {};

  /// Bumped per read, so an older read never draws over a newer one.
  int _reads = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  /// The reviewer of the learner's sheets while upload is on, else null.
  SheetReviewer? get _reviewer {
    if (!widget.uploadReady) return null;
    final given = widget.reviewer;
    if (given != null) return given;
    final uid = signedInUid();
    return uid == null ? null : SheetReviewer.firebase(uid);
  }

  /// The upload while upload is on and an account is known, else null.
  SheetUploader? get _uploader {
    if (!widget.uploadReady) return null;
    final given = widget.uploader;
    if (given != null) return given;
    final uid = signedInUid();
    return uid == null ? null : SheetUploader.firebase(uid);
  }

  /// Reads the waiting and failed sheets. None show when upload is off, or when the read
  /// fails or passes [SheetJobsPanel.waitingTimeout] (reported).
  Future<void> _read() async {
    final read = ++_reads;
    final reviewer = _reviewer;
    if (reviewer == null) return;
    ({List<String> waiting, List<String> failed}) jobs;
    try {
      jobs = await reviewer.jobs().timeout(widget.waitingTimeout);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetJobsReadReason);
      return;
    }
    if (!mounted || read != _reads) return;
    setState(() {
      _waiting = jobs.waiting;
      _failed = jobs.failed;
      _retryFailed.retainAll(jobs.failed);
    });
  }

  /// Reads the jobs again and tells the host.
  Future<void> _changed() async {
    if (!mounted) return;
    widget.onChanged?.call();
    await _read();
  }

  Future<void> _addSheet() async {
    await openAddSheet(context,
        goals: widget.goals,
        uploader: _uploader,
        reviewer: _reviewer,
        uploadReady: widget.uploadReady);
    // The upload's job view may have run the review too.
    await _changed();
  }

  Future<void> _review(String sheetId) async {
    final reviewer = _reviewer;
    if (reviewer == null) return;
    await openSheetReview(context,
        reviewer: reviewer, sheetId: sheetId, goals: widget.goals);
    await _changed();
  }

  /// Try again on the failed sheet [sheetId]: starts its extraction once more, then reads
  /// the jobs again, so the row leaves while the sheet is read. A retry that does not start
  /// is reported and keeps the row, with [kSheetRetryFailedLine].
  Future<void> _retry(String sheetId) async {
    final uploader = _uploader;
    if (uploader == null || _retrying.contains(sheetId)) return;
    setState(() {
      _retrying.add(sheetId);
      _retryFailed.remove(sheetId);
    });
    var failed = false;
    try {
      await uploader.retry(sheetId);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetRetryFailedReason);
      failed = true;
    }
    // Try again stays off through the read, so the row never offers a second retry of a
    // sheet already started.
    if (!failed) await _changed();
    if (!mounted) return;
    setState(() {
      _retrying.remove(sheetId);
      if (failed) _retryFailed.add(sheetId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final canRetry = _uploader != null;
    return Column(
      key: const ValueKey('sheet-jobs'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: QrSecondaryButton(
            key: const ValueKey('sheets-add'),
            label: kAddASheet,
            onPressed: () => unawaited(_addSheet()),
          ),
        ),
        const SizedBox(height: QuietRoomMetrics.space12),
        for (final id in _waiting)
          _row(t, key: ValueKey('sheets-waiting $id'), children: [
            Text(kSheetWaitingLine, style: qrText(t, size: 14, color: t.ink)),
            const SizedBox(height: QuietRoomMetrics.space8),
            QrSecondaryButton(
              key: ValueKey('sheets-check $id'),
              label: kSheetWaitingCheck,
              onPressed: () => unawaited(_review(id)),
            ),
          ]),
        for (final id in _failed)
          _row(t, key: ValueKey('sheets-failed $id'), children: [
            Text(kSheetFailedLine, style: qrText(t, size: 14, color: t.ink)),
            const SizedBox(height: QuietRoomMetrics.space8),
            QrSecondaryButton(
              key: ValueKey('sheets-retry $id'),
              label: kSheetTryAgainLabel,
              onPressed: !canRetry || _retrying.contains(id)
                  ? null
                  : () => unawaited(_retry(id)),
            ),
            if (_retryFailed.contains(id)) ...[
              const SizedBox(height: QuietRoomMetrics.space8),
              Text(kSheetRetryFailedLine,
                  key: ValueKey('sheets-retry-failed $id'),
                  style: qrText(t, size: 13, color: t.clay600)),
            ],
          ]),
      ],
    );
  }

  Widget _row(QuietRoomTokens t,
          {required Key key, required List<Widget> children}) =>
      Container(
        key: key,
        margin: const EdgeInsets.only(bottom: QuietRoomMetrics.space12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}
