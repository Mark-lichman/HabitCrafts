// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The onboarding material step (plan 2026-12-11-onboarding, Task 14, D2, D3, D7). It offers
// three choices, in this order:
//   * "Add your study sheet" (D3). While [kSheetUploadReady] is true, a tap opens the sheet
//     upload (plan 2026-12-16-sheet-upload-and-extraction, Task 3, D12, PIN-12): the same
//     screen as everywhere else, lib/quiet_room/sheets/sheet_job_widget.dart. The upload adds
//     the sheet's material itself, so the step only moves on with it. While the flag is false
//     (an eval miss keeps it off, D20), a tap opens a plain sheet that says reading your own
//     sheets comes in the next update and points to the samples. It uploads nothing and saves
//     nothing.
//   * "Try a sample sheet" (D7). The list comes from `samples/jp/index.json`, which
//     pipeline/jp/course_upload.py --sample writes: `{"samples": [{"id", "title",
//     "sheetCount"}]}`. A tap on a sample reads its `jp_lessons.json` and shows what it holds
//     (its sheets, lessons and words, and a few of the words) before the learner adds it.
//   * "I am new to Japanese": the starter course built into the app (D6).
// A pick hands a [CourseMaterial] to the onboarding screen (onboarding_widget.dart), which adds
// it to the account, marks onboarding done and opens the first practice (plan
// 2026-12-19-navigation-and-journeys, Task 13, D9). This step is the whole first run. Every
// line on it uses plain words (D4).

import 'dart:convert';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart';
import '/quiet_room/materials.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/sheets/sheet_job_widget.dart';
import '/quiet_room/sheets/sheet_upload.dart';

/// The switch for reading a learner's own study sheet (D3, D12). It is true only while the
/// committed sheet eval (pipeline/jp/tests/fixtures/sheets/eval_report.json) records a pass
/// (D20, PIN-20): `sheet_eval.py check` fails a recorded miss with the switch on. While it is
/// true, "Add your study sheet" opens the upload. While it is false, it shows
/// [kNextUpdateLine] and uploads nothing.
const bool kSheetUploadReady = false;

/// The three material choices, in their D2 order.
const String kAddSheetLabel = 'Add your study sheet';
const String kTrySampleLabel = 'Try a sample sheet';
const String kNewToJapaneseLabel = 'I am new to Japanese';

/// The next-update sheet (D3).
const String kNextUpdateLine =
    'Reading your own sheets comes in the next update. Try a sample for now.';
const String kNextUpdateTrySample = 'Try a sample';

/// The button that adds the sample on show.
const String kAddSampleLabel = 'Add this sample';

/// The button that retries a read that failed.
const String kTryAgainLabel = 'Try again';

/// What a learner reads when the sample list or a sample does not load.
const String kSamplesFailedLine =
    'The samples did not load. Check the connection and try again.';
const String kSampleFailedLine =
    'This sample did not load. Check the connection and try again.';

/// The reasons a failed read carries to the crash reporter.
const String kSamplesFailedReason = 'onboarding: sample list read';
const String kSampleFailedReason = 'onboarding: sample read';

/// The list of samples, beside the sample folders in `samples/jp/`.
const String kSampleIndexFile = 'index.json';

/// The most words a sample shows before it is added.
const int _exampleCount = 5;

/// One sample in `samples/jp/index.json`.
@immutable
class SampleSummary {
  const SampleSummary({required this.id, required this.title, this.sheetCount});

  final String id;
  final String title;

  /// How many sheets made the sample, or null when the index does not say.
  final int? sheetCount;
}

/// The samples listed in a decoded `index.json`. A row with an id [isSampleId] refuses, with no
/// title, or with an id already listed is skipped.
List<SampleSummary> parseSampleIndex(Object? doc) {
  final rows = doc is Map ? doc['samples'] : null;
  if (rows is! List) return const [];
  final seen = <String>{};
  return [
    for (final r in rows)
      if (r is Map &&
          r['id'] is String &&
          isSampleId(r['id'] as String) &&
          r['title'] is String &&
          (r['title'] as String).trim().isNotEmpty &&
          seen.add(r['id'] as String))
        SampleSummary(
          id: r['id'] as String,
          title: (r['title'] as String).trim(),
          sheetCount: r['sheetCount'] is int && (r['sheetCount'] as int) > 0
              ? r['sheetCount'] as int
              : null,
        ),
  ];
}

/// What one sample holds, read from its decoded `jp_lessons.json`.
@immutable
class SampleHoldings {
  const SampleHoldings(
      {required this.lessonCount,
      required this.wordCount,
      this.examples = const []});

  final int lessonCount;
  final int wordCount;

  /// A few of its words, each with what it means.
  final List<({String word, String meaning})> examples;
}

/// Counts the lessons and words of a decoded words file and takes its first few words.
SampleHoldings parseSampleHoldings(Object? doc) {
  final lessons = doc is Map ? doc['lessons'] : null;
  if (lessons is! List) {
    return const SampleHoldings(lessonCount: 0, wordCount: 0);
  }
  var lessonCount = 0;
  var wordCount = 0;
  final examples = <({String word, String meaning})>[];
  for (final lesson in lessons) {
    final items = lesson is Map ? lesson['items'] : null;
    if (items is! List) continue;
    lessonCount++;
    for (final item in items) {
      if (item is! Map) continue;
      wordCount++;
      if (examples.length >= _exampleCount) continue;
      // The example shows the kana. A learner who knows no kanji reads it.
      final kana = item['kana'];
      final gloss = item['gloss'];
      final word = kana is String ? kana : '';
      if (word.isNotEmpty && gloss is String && gloss.isNotEmpty) {
        examples.add((word: word, meaning: gloss));
      }
    }
  }
  return SampleHoldings(
      lessonCount: lessonCount, wordCount: wordCount, examples: examples);
}

/// The shared samples: the list and each sample's words file. The app reads them from Storage
/// ([firebaseSampleShelf]). Tests pass their own readers.
class SampleShelf {
  SampleShelf({required this.readIndex, required this.readSample});

  /// The bytes of `samples/jp/index.json`.
  final Future<Uint8List> Function() readIndex;

  /// The bytes of the file [name] in the sample [id]'s folder.
  final Future<Uint8List> Function(String id, String name) readSample;

  /// The samples the index lists.
  Future<List<SampleSummary>> samples() async =>
      parseSampleIndex(json.decode(utf8.decode(await readIndex())));

  /// What the sample [id] holds.
  Future<SampleHoldings> holdings(String id) async => parseSampleHoldings(
      json.decode(utf8.decode(await readSample(id, kCourseLessonsFile))));
}

/// The largest sample file the onboarding reads.
const int _maxDownloadBytes = 32 * 1024 * 1024;

/// The samples in Storage under `samples/jp/`, which any signed-in learner may read
/// (firebase/storage.rules).
SampleShelf firebaseSampleShelf() {
  Future<Uint8List> read(String path) async {
    final bytes =
        await FirebaseStorage.instance.ref(path).getData(_maxDownloadBytes);
    if (bytes == null) throw CourseUnavailable('$path is empty');
    return bytes;
  }

  return SampleShelf(
    readIndex: () => read('$kSamplesFolder/$kSampleIndexFile'),
    readSample: (id, name) {
      if (!isSampleId(id)) {
        throw CourseUnavailable('not a sample id: $id');
      }
      return read('$kSamplesFolder/$id/$name');
    },
  );
}

/// "3 sheets", "1 sheet".
String _count(int n, String one) => '$n ${n == 1 ? one : '${one}s'}';

/// The material choices, the sample list and one sample's holdings.
class MaterialStep extends StatefulWidget {
  const MaterialStep({
    super.key,
    required this.shelf,
    required this.onPick,
    this.onSheetAdded,
    this.uploader,
    this.uploadReady = kSheetUploadReady,
  });

  final SampleShelf shelf;

  /// Adds the picked material and opens the first practice. It reports its own failures.
  final Future<void> Function(CourseMaterial material) onPick;

  /// Opens the first practice with a sheet the upload already added to the account. It
  /// reports its own failures. Null shows the next-update sheet.
  final Future<void> Function(CourseMaterial sheet)? onSheetAdded;

  /// The sheet upload. Null shows the next-update sheet.
  final SheetUploader? uploader;

  /// Whether "Add your study sheet" opens the upload: [kSheetUploadReady]. Tests pass their
  /// own.
  final bool uploadReady;

  @override
  State<MaterialStep> createState() => _MaterialStepState();
}

enum _View { choices, samples, sample }

class _MaterialStepState extends State<MaterialStep> {
  _View _view = _View.choices;
  bool _busy = false;

  /// The sheet the upload added from this step, kept after a failed step save.
  String? _addedSheetId;

  Future<List<SampleSummary>>? _samples;
  SampleSummary? _sample;
  Future<SampleHoldings>? _holdings;

  /// Runs [read] and reports its failure. The failure stays on the returned future for the
  /// screen's FutureBuilder, which listens only from the next frame, so the future is marked
  /// handled here and never reaches the zone as an uncaught error.
  Future<T> _reported<T>(Future<T> Function() read, String reason) {
    Future<T> run() async {
      try {
        return await read();
      } catch (e, s) {
        reportCaught(e, s, reason: reason);
        rethrow;
      }
    }

    return run()..ignore();
  }

  void _openSamples() => setState(() {
        _view = _View.samples;
        _samples ??= _reported(widget.shelf.samples, kSamplesFailedReason);
      });

  void _retrySamples() => setState(() {
        _samples = _reported(widget.shelf.samples, kSamplesFailedReason);
      });

  void _openSample(SampleSummary sample) => setState(() {
        _view = _View.sample;
        _sample = sample;
        _holdings = _reported(
            () => widget.shelf.holdings(sample.id), kSampleFailedReason);
      });

  Future<void> _pick(CourseMaterial material) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPick(material);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addSheet() async {
    final uploader = widget.uploader;
    final onAdded = widget.onSheetAdded;
    if (widget.uploadReady && uploader != null && onAdded != null) {
      if (_busy) return;
      setState(() => _busy = true);
      try {
        // A sheet this step already added skips the upload, so a tap after a failed step
        // save only saves the step again and never adds a second sheet.
        final id =
            _addedSheetId ?? await openSheetUpload(context, uploader: uploader);
        if (id != null) _addedSheetId = id;
        if (id != null && mounted) {
          await onAdded(CourseMaterial.sheet(id));
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    final trySample = await showNextUpdateSheet(context);
    if (trySample == true && mounted) _openSamples();
  }

  @override
  Widget build(BuildContext context) => switch (_view) {
        _View.choices => _choices(),
        _View.samples => _sampleList(),
        _View.sample => _sampleShown(),
      };

  Widget _choices() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OnboardingChoiceCard(
            key: const ValueKey('material-sheet'),
            title: kAddSheetLabel,
            line: 'Use the sheets from your own class.',
            onTap: _busy ? null : _addSheet,
          ),
          const SizedBox(height: QuietRoomMetrics.space12),
          OnboardingChoiceCard(
            key: const ValueKey('material-sample'),
            title: kTrySampleLabel,
            line: 'Start with a ready sheet from a teacher.',
            onTap: _busy ? null : _openSamples,
          ),
          const SizedBox(height: QuietRoomMetrics.space12),
          OnboardingChoiceCard(
            key: const ValueKey('material-starter'),
            title: kNewToJapaneseLabel,
            line: 'Start from the very first sounds.',
            onTap: _busy ? null : () => _pick(CourseMaterial.starter()),
          ),
        ],
      );

  Widget _sampleList() {
    final t = QuietRoomTokens.of(context);
    return FutureBuilder<List<SampleSummary>>(
      future: _samples,
      builder: (context, snap) {
        final children = <Widget>[];
        if (snap.hasError) {
          children.addAll([
            Text(kSamplesFailedLine, style: qrText(t, color: t.clay600)),
            const SizedBox(height: QuietRoomMetrics.space12),
            QrSecondaryButton(label: kTryAgainLabel, onPressed: _retrySamples),
          ]);
        } else if (!snap.hasData) {
          children.add(Text('Loading the samples…',
              style: qrText(t, color: t.inkMuted)));
        } else if (snap.data!.isEmpty) {
          children.add(Text('There are no samples yet.',
              style: qrText(t, color: t.inkMuted)));
        } else {
          for (final s in snap.data!) {
            children.addAll([
              OnboardingChoiceCard(
                key: ValueKey('sample-${s.id}'),
                title: s.title,
                line: s.sheetCount == null
                    ? null
                    : _count(s.sheetCount!, 'sheet'),
                onTap: _busy ? null : () => _openSample(s),
              ),
              const SizedBox(height: QuietRoomMetrics.space12),
            ]);
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pick a sample to see what it holds.',
                style: qrText(t, color: t.inkMuted)),
            const SizedBox(height: QuietRoomMetrics.space16),
            ...children,
            const SizedBox(height: QuietRoomMetrics.space8),
            Align(
              alignment: Alignment.centerLeft,
              child: QrQuietLink(
                label: 'Other choices',
                onPressed: () => setState(() => _view = _View.choices),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _sampleShown() {
    final t = QuietRoomTokens.of(context);
    final sample = _sample!;
    return FutureBuilder<SampleHoldings>(
      future: _holdings,
      builder: (context, snap) {
        final children = <Widget>[];
        if (snap.hasError) {
          children.addAll([
            Text(kSampleFailedLine, style: qrText(t, color: t.clay600)),
            const SizedBox(height: QuietRoomMetrics.space12),
            QrSecondaryButton(
                label: kTryAgainLabel, onPressed: () => _openSample(sample)),
          ]);
        } else if (!snap.hasData) {
          children.add(
              Text('Loading the sample…', style: qrText(t, color: t.inkMuted)));
        } else {
          final h = snap.data!;
          children.addAll([
            Text(
              [
                if (sample.sheetCount != null)
                  _count(sample.sheetCount!, 'sheet'),
                _count(h.lessonCount, 'lesson'),
                _count(h.wordCount, 'word'),
              ].join(' · '),
              style: qrText(t, size: 15, weight: FontWeight.w600),
            ),
            if (h.examples.isNotEmpty) ...[
              const SizedBox(height: QuietRoomMetrics.space12),
              Text('Some of its words:', style: qrText(t, color: t.inkMuted)),
              const SizedBox(height: QuietRoomMetrics.space4),
              for (final e in h.examples)
                Text('${e.word} · ${e.meaning}', style: qrText(t, size: 15)),
            ],
            const SizedBox(height: QuietRoomMetrics.space24),
            QrPrimaryButton(
              label: kAddSampleLabel,
              onPressed:
                  _busy ? null : () => _pick(CourseMaterial.sample(sample.id)),
            ),
          ]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(sample.title,
                style: qrText(t, size: 18, weight: FontWeight.w600)),
            const SizedBox(height: QuietRoomMetrics.space8),
            ...children,
            const SizedBox(height: QuietRoomMetrics.space8),
            Align(
              alignment: Alignment.centerLeft,
              child: QrQuietLink(
                label: 'All samples',
                onPressed: () => setState(() => _view = _View.samples),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Opens the next-update sheet (D3). It completes true when the learner asks for the samples.
///
/// With [offerSample] false, as on Your tree (plan 2026-12-16-lessons-and-learning-tree,
/// Task 11), which has no sample list to open, the sheet shows [kNextUpdateOnlyLine] and
/// Close only, so it offers no button that leads nowhere.
Future<bool?> showNextUpdateSheet(BuildContext context,
        {bool offerSample = true}) =>
    showModalBottomSheet<bool>(
      context: context,
      backgroundColor: QuietRoomTokens.of(context).surfaceRaised,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(QuietRoomMetrics.radiusLg))),
      builder: (sheet) => _NextUpdateSheet(offerSample: offerSample),
    );

/// The next-update line where the sheet offers no sample.
const String kNextUpdateOnlyLine =
    'Reading your own sheets comes in the next update.';

/// D3: the sheet that says a learner's own sheet comes in the next update. Pops true when the
/// learner asks for the samples.
class _NextUpdateSheet extends StatelessWidget {
  const _NextUpdateSheet({required this.offerSample});

  final bool offerSample;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return SafeArea(
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: QuietRoomMetrics.readMax),
          child: Padding(
            padding: const EdgeInsets.all(QuietRoomMetrics.space24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const QrHeading('Your study sheet', size: 22),
                const SizedBox(height: QuietRoomMetrics.space12),
                Text(offerSample ? kNextUpdateLine : kNextUpdateOnlyLine,
                    style: qrText(t, size: 15)),
                const SizedBox(height: QuietRoomMetrics.space24),
                if (offerSample) ...[
                  QrPrimaryButton(
                    label: kNextUpdateTrySample,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: QuietRoomMetrics.space8),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: QrQuietLink(
                    label: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One tappable choice: a title and a plain line under it. A null [onTap] turns it off.
class OnboardingChoiceCard extends StatelessWidget {
  const OnboardingChoiceCard(
      {super.key, required this.title, this.line, this.onTap});

  final String title;
  final String? line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final radius = BorderRadius.circular(QuietRoomMetrics.radiusMd);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
              color: t.border, width: QuietRoomMetrics.strokeHairline),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
            child: Padding(
              padding: const EdgeInsets.all(QuietRoomMetrics.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: qrText(t,
                          size: 16,
                          weight: FontWeight.w600,
                          color: t.inkStrong)),
                  if (line != null) ...[
                    const SizedBox(height: QuietRoomMetrics.space4),
                    Text(line!, style: qrText(t, color: t.inkMuted)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
