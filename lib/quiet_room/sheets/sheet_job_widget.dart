// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The upload screen and the job view of a learner's own study sheet (plan
// 2026-12-16-sheet-upload-and-extraction, Task 3, D12, PIN-12). [openSheetUpload] opens the
// screen. Onboarding's "Add your study sheet" (onboarding/material_step.dart) and Your
// tree's Add a sheet (tree/your_tree_widget.dart) open it while `kSheetUploadReady` is true.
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
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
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
/// null when the learner closed it before a sheet was added.
Future<String?> openSheetUpload(BuildContext context,
    {required SheetUploader uploader, SheetReviewer? reviewer}) async {
  final result = SheetUploadResult();
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) =>
        SheetUploadPage(uploader: uploader, result: result, reviewer: reviewer),
  ));
  return result.sheetId;
}

/// The upload screen: pick, upload, then the job view.
class SheetUploadPage extends StatefulWidget {
  const SheetUploadPage(
      {super.key, required this.uploader, this.result, this.reviewer});

  /// The review the job view opens. Null uses the uploader's account on Firebase.
  final SheetReviewer? reviewer;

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
          await widget.uploader.add(id);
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
