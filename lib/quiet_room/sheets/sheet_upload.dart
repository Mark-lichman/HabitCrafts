// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The learner's own study sheet: the upload and the job it starts (plan
// 2026-12-16-sheet-upload-and-extraction, Task 3, D8, D12, PIN-12). The screen is
// sheet_job_widget.dart.
//
// The contract with the extraction (firebase/sheet_functions/extract.js):
// - The app uploads the sheet's pages, PDFs or pictures, under `users/{uid}/sheets/{id}/`,
//   named `page-1`, `page-2` and so on in the order the learner picked them, then adds the
//   material `users/{uid}/jp_materials/{id}` with kind `sheet` and status `extracting`.
//   Adding the material starts the extraction. A sheet added for a goal (Add a sheet's goal
//   picker, plan 2026-12-26, Task 3.1) also carries that goal's id in
//   [kSheetPickedGoalField]. The function never reads it. It also carries the name of the
//   first picked file in [kSheetSourceNameField], which Library > Lessons shows (plan
//   2026-12-26, Task 4.1, PIN-14). The function never reads it.
// - The function claims the sheet by writing `extractionStartedAt`, then moves `status` to
//   `review` or `failed`. A failed material names why in `failure`. When the upload holds
//   more than the page cap, the function reads the first pages only and records
//   `cutPages: {read: n}`.
// - To try again, the app deletes the material and adds it again with the same id, so the
//   pages stay where they are and the extraction starts once more.
// - The function stops at [kExtractionTimeout]. A run killed there never reaches its own
//   catch block, so the material would stay in `extracting` for good. [SheetJob.stage] shows
//   such a material as failed once the timeout has passed, and the job view offers the same
//   retry the failed state offers. The same holds for a material the function never claimed,
//   from the time it was added.
// - `extractionStartedAt` is on the server clock and the job view runs on the device clock.
//   The add writes the device's `addedAt` and the server's `addedServerAt` together, and
//   their gap moves the start onto the device clock. A fast device clock never shows a
//   running extraction as failed early. The gap also holds the time the add took to reach
//   the server, so a slow or queued add moves the deadline earlier by that time.
//
// Every Firebase client is a parameter, so tests run on fake_cloud_firestore and a fake page
// store.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '/quiet_room/materials.dart';

/// The extraction function's timeout: `timeoutSeconds` in firebase/sheet_functions/index.js.
/// A sheet still extracting this long after its start is shown as failed.
const Duration kExtractionTimeout = Duration(seconds: 300);

/// The material field the server stamps (`FieldValue.serverTimestamp()`) in the same write
/// as the device's `addedAt`. The gap between the two is the device clock's offset from the
/// server clock plus the time the add took to reach the server, so [SheetJob] can read the
/// server's `extractionStartedAt` on the device. See [SheetJob.serverAhead] for the limit.
const String kSheetAddedServerAtField = 'addedServerAt';

/// The material field that holds the small goal id the learner picked at Add a sheet (plan
/// 2026-12-26, Task 3.1, PIN-3). The goal offer after Looks right reads it and starts with
/// that goal chosen (`SheetGoalLinks.pickedGoal`, goal_linking_widget.dart). Link still saves
/// the links and runs the AI sort.
const String kSheetPickedGoalField = 'pickedGoalId';

/// The most pages the extraction reads: `PAGE_CAP` in firebase/sheet_functions/config.js.
const int kSheetPageCap = 4;

/// The largest page file the extraction reads: `MAX_PAGE_BYTES` in
/// firebase/sheet_functions/config.js. A larger file is refused before it uploads.
const int kSheetMaxFileBytes = 20 * 1024 * 1024;

/// The file types a sheet's page may have, by extension, with the type each uploads as.
/// Each is a page type of firebase/sheet_functions/extract.js.
const Map<String, String> kSheetFileTypes = {
  'pdf': 'application/pdf',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
};

/// The Storage folder of the sheet [sheetId] of the account [uid].
String sheetFolder(String uid, String sheetId) => 'users/$uid/sheets/$sheetId/';

/// One picked file: a PDF or a picture of the sheet.
@immutable
class SheetFile {
  const SheetFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  /// The lower-case extension, or '' when the name has none.
  String get extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  /// The type the file uploads as, or null for a type the extraction cannot read.
  String? get contentType => kSheetFileTypes[extension];
}

/// Why picked files cannot upload, in plain words for the learner.
const String kSheetNoFilesLine = 'Pick a PDF or at least one picture.';
const String kSheetFileTypeLine =
    'Pick a PDF or pictures (JPG, PNG or WEBP). Other files cannot be read.';
const String kSheetFileSizeLine =
    'One of the files is too large. Each file can be up to 20 MB.';

/// The reason [files] cannot upload, or null when they can.
String? sheetFilesProblem(List<SheetFile> files) {
  if (files.isEmpty) return kSheetNoFilesLine;
  if (files.any((f) => f.contentType == null)) return kSheetFileTypeLine;
  if (files.any((f) => f.bytes.length > kSheetMaxFileBytes)) {
    return kSheetFileSizeLine;
  }
  return null;
}

/// The stages a sheet's job shows.
enum SheetStage { extracting, review, failed, ready }

/// A sheet material as its job view reads it.
@immutable
class SheetJob {
  const SheetJob({
    required this.id,
    required this.status,
    this.startedAt,
    this.addedAt,
    this.addedServerAt,
    this.pagesRead,
    this.failure,
  });

  /// Reads the material document [id]'s fields. A time may be a Firestore [Timestamp] or a
  /// [DateTime]. A status this build does not know reads as extracting.
  factory SheetJob.fromMap(String id, Map<String, Object?> data) {
    final status = switch (data['status']) {
      kSheetReview => SheetStage.review,
      kSheetFailed => SheetStage.failed,
      kSheetReady => SheetStage.ready,
      _ => SheetStage.extracting,
    };
    final cut = data['cutPages'];
    final read = cut is Map ? cut['read'] : null;
    final failure = data['failure'];
    return SheetJob(
      id: id,
      status: status,
      startedAt: _time(data['extractionStartedAt']),
      addedAt: _time(data['addedAt']),
      addedServerAt: _time(data[kSheetAddedServerAtField]),
      pagesRead: read is int && read > 0 ? read : null,
      failure: failure is String ? failure : null,
    );
  }

  final String id;

  /// The stage the material's `status` names.
  final SheetStage status;

  /// When the extraction claimed the sheet (`extractionStartedAt`), or null before. The
  /// function writes it, so it is on the server clock.
  final DateTime? startedAt;

  /// When the learner added the sheet, on the clock of the device that added it.
  final DateTime? addedAt;

  /// When the server stored the add ([kSheetAddedServerAtField]), on the server clock. Null
  /// until the write reaches the server.
  final DateTime? addedServerAt;

  /// The pages the extraction read when it cut the upload (`cutPages.read`), else null.
  final int? pagesRead;

  /// Why the extraction failed (`failure`), for a failed sheet.
  final String? failure;

  /// How far the server clock runs ahead of the adding device's clock: [addedServerAt] less
  /// [addedAt], two stamps of one write. Null while either is unknown.
  ///
  /// It also holds however long the add took to reach the server: [addedAt] is read when
  /// [SheetUploader.add] is called, and [addedServerAt] is stamped when the write commits. A
  /// slow add, or one held offline, widens the gap by its wait and moves [deadline] that
  /// much earlier. A wait of [kExtractionTimeout] or more shows a claimed sheet as failed
  /// right after the claim. The case is rare: the page upload just before the add needs the
  /// network, and the job view opens only after the add resolves. Try again recovers it.
  Duration? get serverAhead {
    final server = addedServerAt;
    final device = addedAt;
    return server == null || device == null ? null : server.difference(device);
  }

  /// The time the extraction must have finished by, on the device clock. [now] is that
  /// clock too, so the device never compares its own time with a server time.
  ///
  /// - Claimed: [kExtractionTimeout] after [startedAt], a server time, moved onto the device
  ///   clock by [serverAhead]. Null while [serverAhead] is unknown.
  /// - Not claimed: [kExtractionTimeout] after [addedAt], which this device wrote by its own
  ///   clock. Null when [addedAt] is unknown.
  ///
  /// The job view follows only a sheet its own device added, so [serverAhead] is that
  /// device's offset plus the add's wait to reach the server. A write held offline widens
  /// that offset by the wait and moves the claimed deadline that much earlier. The job view
  /// opens only after the add resolves, so the case is rare.
  DateTime? get deadline {
    final start = startedAt;
    if (start == null) return addedAt?.add(kExtractionTimeout);
    final ahead = serverAhead;
    return ahead == null ? null : start.subtract(ahead).add(kExtractionTimeout);
  }

  /// True when the sheet is still extracting past [deadline] at [now], a device time: the
  /// run stopped without writing its outcome.
  bool timedOut(DateTime now) {
    final end = deadline;
    return status == SheetStage.extracting && end != null && now.isAfter(end);
  }

  /// The stage to show at [now]. A sheet extracting past its deadline shows as failed.
  SheetStage stage(DateTime now) => timedOut(now) ? SheetStage.failed : status;
}

DateTime? _time(Object? value) => switch (value) {
      Timestamp t => t.toDate().toUtc(),
      DateTime d => d.toUtc(),
      _ => null,
    };

/// Stores the bytes of one page at a Storage path with its content type.
typedef PutSheetPage = Future<void> Function(
    String path, Uint8List bytes, String contentType);

/// Asks the learner for files. Completes null when the learner picks nothing.
typedef PickSheetFiles = Future<List<SheetFile>?> Function();

/// The file picker: a PDF or pictures, several at once, with their bytes.
Future<List<SheetFile>?> pickSheetFiles() async {
  final picked = await FilePicker.platform.pickFiles(
    allowMultiple: true,
    type: FileType.custom,
    allowedExtensions: kSheetFileTypes.keys.toList(),
    withData: true,
  );
  if (picked == null) return null;
  return [
    for (final f in picked.files)
      // withData asked for the bytes. A file with none could not be read, and is left out.
      if (f.bytes != null) SheetFile(name: f.name, bytes: f.bytes!),
  ];
}

/// Uploads a learner's sheet, adds its material, and follows its job.
class SheetUploader {
  SheetUploader({
    required this.uid,
    required this.firestore,
    required this.putPage,
    this.pick = pickSheetFiles,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  /// The signed-in account's uploader, on Firebase.
  factory SheetUploader.firebase(String uid) => SheetUploader(
        uid: uid,
        firestore: FirebaseFirestore.instance,
        putPage: (path, bytes, type) async {
          await FirebaseStorage.instance
              .ref(path)
              .putData(bytes, SettableMetadata(contentType: type));
        },
      );

  final String uid;
  final FirebaseFirestore firestore;
  final PutSheetPage putPage;
  final PickSheetFiles pick;

  /// The clock. The job view reads it to tell when a run has timed out.
  final DateTime Function() now;

  CollectionReference<Map<String, dynamic>> get _materials =>
      firestore.collection('users/$uid/jp_materials');

  /// Uploads [files] as the pages of a new sheet, in their order, and returns its id. It adds
  /// no material: [add] does, and that starts the extraction. Throws [ArgumentError] when
  /// [sheetFilesProblem] refuses the files.
  Future<String> upload(List<SheetFile> files) async {
    final problem = sheetFilesProblem(files);
    if (problem != null) throw ArgumentError(problem);
    final id = _materials.doc().id;
    final folder = sheetFolder(uid, id);
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      await putPage(
          '${folder}page-${i + 1}.${f.extension}', f.bytes, f.contentType!);
    }
    return id;
  }

  /// Adds the sheet [sheetId] to the account, which starts its extraction. The material
  /// carries the device's `addedAt` and the server's [kSheetAddedServerAtField], so
  /// [SheetJob.deadline] can judge the timeout on one clock.
  Future<void> add(String sheetId) => _set(sheetId, null);

  /// [add] with the goal the learner picked at Add a sheet, [pickedGoalId], in
  /// [kSheetPickedGoalField], so the goal offer after Looks right starts with that goal
  /// chosen (plan 2026-12-26, Task 3.1, PIN-3). [sourceName], the name of the first picked
  /// file, goes in [kSheetSourceNameField], so Library > Lessons names the sheet by it (Task
  /// 4.1, PIN-14). With neither it is [add].
  Future<void> addForGoal(String sheetId, String? pickedGoalId,
      {String? sourceName}) {
    final goal =
        pickedGoalId == null || pickedGoalId.isEmpty ? null : pickedGoalId;
    final name =
        sourceName == null || sourceName.trim().isEmpty ? null : sourceName;
    return goal == null && name == null
        ? add(sheetId)
        : _set(sheetId, goal, sourceName: name);
  }

  Future<void> _set(String sheetId, String? pickedGoalId,
          {String? sourceName}) =>
      _materials.doc(sheetId).set({
        ...CourseMaterial.sheet(sheetId, addedAt: now().toUtc()).toMap(),
        kSheetAddedServerAtField: FieldValue.serverTimestamp(),
        if (pickedGoalId != null) kSheetPickedGoalField: pickedGoalId,
        if (sourceName != null) kSheetSourceNameField: sourceName,
      });

  /// Starts the extraction of the sheet [sheetId] again: deletes its material and adds it
  /// once more, since only a new material starts the function. Its pages stay, and so do
  /// the goal picked at Add a sheet and the source file name.
  Future<void> retry(String sheetId) async {
    final ref = _materials.doc(sheetId);
    final data = (await ref.get()).data();
    final picked = data?[kSheetPickedGoalField];
    final name = data?[kSheetSourceNameField];
    await ref.delete();
    await addForGoal(sheetId, picked is String ? picked : null,
        sourceName: name is String ? name : null);
  }

  /// The sheet [sheetId]'s job, at each change. Null while the material is absent.
  Stream<SheetJob?> watch(String sheetId) =>
      _materials.doc(sheetId).snapshots().map((snap) {
        final data = snap.data();
        return data == null ? null : SheetJob.fromMap(sheetId, data);
      });
}
