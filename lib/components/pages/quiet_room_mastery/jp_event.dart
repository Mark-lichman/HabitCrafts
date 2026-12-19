// One event of the Japanese study record, as two devices share it (plan 2026-11-19, Task 1,
// D3, PIN-3, PIN-12, PIN-16).
//
// Every logged event carries a global id, the id of the device that wrote it, and its event
// time. Row ids stay local to one store; the event id is the same on every device, so a merge of
// two logs drops a duplicate by id alone. Two events are equal when their ids are (operator
// ruling, Checkpoint 2026-11-19).
//
// Eight kinds:
//   attempt      one answer (attempt.dart); the body is the attempt's JSON without ids
//   seed         one seeded item (jp_store.dart `SeedEvent`): itemId, dueDay, atUtc
//   note         a learner note set or cleared: itemId, note (null clears it)
//   discuss      a Discuss mark set or cleared: itemId, note (when set with one), cleared
//   speak_score  one say-it score; the body is the score log's own entry
//   last_lesson  the last grammar lesson opened: lessonId
//   studied      one lesson marked studied or not (plan 2026-11-30, Task 5, D10): lessonKind
//                (`words` or `grammar`), lesson (its number), on (true or false); studied.dart
//   lesson_done  a lesson's first run ended, its last answerable try answered (plan
//                2026-12-16, Task 5, D4, PIN-4): lessonId
// Attempts and seeds are the replayed log. The other six never reach the replay: a note, a
// Discuss mark, the last lesson and a studied lesson resolve to the event with the latest event
// time, ties broken by the larger event id, so every device lands on the same value (last write
// wins). A lesson_done event replaces nothing: the lessons done are every lesson one names
// ([resolveLessonsDone]), so a later run of one is a repeat on every device. A build before it
// keeps it as an unknown kind.
//
// An unknown kind (plan 2026-11-30, Task 1, D3): a kind a later build writes reads as
// `JpEventKind.unknown`, never a throw. The event keeps its raw wire name ([JpEvent.wire]) and
// its body unchanged, every store keeps it as an opaque side event, and sync and export write it
// back under its raw name. It names no subject and never reaches the replay.
//
// Two id forms. A new event takes a random (version 4) UUID (`newEventId`). A legacy row, one
// written before event ids (the store's one-time migration, a pre-v3 import, and the one-time
// import of the old say-it scores and last lesson), takes a name-based (version 5) UUID of its
// content (`legacyEventId`): its kind and its key fields (an answer's time, item and session;
// see `LegacyEventIds` in jp_store.dart, and speak_lesson_events.dart for a score and the last
// lesson) (operator ruling, Checkpoint 2026-11-19). The same old row gets the same id on every
// device, so a restored old backup maps onto the events already uploaded. A legacy event
// carries no device id (null), so the phone's migration and a web import of the same old backup
// derive the same event, byte for byte.
//
// The Firestore map form (`toFirestore`) holds only JSON values, so this file needs no Firestore
// import and stays pure.

import 'dart:convert';
import 'dart:math';

// A transitive package (pubspec.lock), already imported by apple_auth.dart; pure Dart, so it
// runs on the web too.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha1;

/// The map form's own version, written as `v`.
const int kJpEventMapVersion = 1;

/// The subject every `last_lesson` event shares: there is one last lesson per learner.
const String kLastLessonSubject = 'last_lesson';

/// The `lessonKind` of a `studied` event for a word lesson.
const String kStudiedWords = 'words';

/// The `lessonKind` of a `studied` event for a grammar lesson.
const String kStudiedGrammar = 'grammar';

/// The subject of a `studied` event's [body]: its lesson kind and number (`words:12`), or null
/// when the body names no lesson kind this build knows or no whole lesson number. Such an event
/// is kept unchanged and moves nothing.
String? studiedSubjectOf(Map<String, dynamic> body) {
  final kind = body['lessonKind'];
  final lesson = body['lesson'];
  if (kind != kStudiedWords && kind != kStudiedGrammar) return null;
  if (lesson is! int) return null;
  return '$kind:$lesson';
}

/// The eight event kinds and their wire names, plus [unknown]: a kind this build does not know.
enum JpEventKind {
  attempt('attempt'),
  seed('seed'),
  note('note'),
  discuss('discuss'),
  speakScore('speak_score'),
  lastLesson('last_lesson'),
  studied('studied'),
  lessonDone('lesson_done'),

  /// A kind a later build writes. It has no wire name of its own: the event keeps the raw
  /// name it arrived with ([JpEvent.wire]).
  unknown('');

  const JpEventKind(this.wire);

  /// The name written to the map form and the export. Empty for [unknown].
  final String wire;

  /// The eight kinds this build knows, without [unknown].
  static List<JpEventKind> get known => [
        for (final k in values)
          if (k != unknown) k
      ];

  /// The kind named [wire], or [unknown] for a name no kind has. Never throws (D3).
  static JpEventKind fromWire(Object? wire) => values
      .firstWhere((k) => k != unknown && k.wire == wire, orElse: () => unknown);

  /// Whether the replay reads this kind: attempts and seeds. Never [unknown].
  bool get replayed => this == attempt || this == seed;
}

final Random _random = Random.secure();

/// A new global event id: a random (version 4) UUID.
String newEventId() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  return _uuid(b, 0x40);
}

/// The namespace of every legacy id: a fixed random UUID, so no other name-based id collides.
const List<int> _kLegacyNamespace = [
  0x6b, 0x2f, 0x1d, 0x3e, 0x58, 0x0a, 0x4c, 0x7f, //
  0x9a, 0x41, 0xe2, 0x05, 0x83, 0xd6, 0x2c, 0x91,
];

/// The legacy id of a row written before event ids: a version 5 UUID of [kind], its key
/// [fields] (an answer's time, item and session; see `LegacyEventIds` in jp_store.dart, and
/// speak_lesson_events.dart for a score and the last lesson) and the [occurrence], which counts
/// earlier rows with the same key in append order. Pure and the same on every device.
String legacyEventId(JpEventKind kind, List<Object?> fields,
    {int occurrence = 0}) {
  final name = utf8.encode(jsonEncode([kind.wire, ...fields, occurrence]));
  final digest = sha1.convert([..._kLegacyNamespace, ...name]).bytes;
  return _uuid(digest.sublist(0, 16), 0x50);
}

/// The UUID text of 16 bytes [b], with [version] (0x40 or 0x50) and the RFC 4122 variant set.
String _uuid(List<int> b, int version) {
  final bytes = [...b];
  bytes[6] = (bytes[6] & 0x0f) | version;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex =
      [for (final x in bytes) x.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// One event of the study record.
class JpEvent {
  /// [wire] is the raw kind name. It is required, non-empty and no known kind's name for an
  /// [JpEventKind.unknown] event, and ignored for a known one, which writes its own name.
  JpEvent({
    required this.eventId,
    this.deviceId,
    required DateTime atUtc,
    required this.kind,
    required Map<String, dynamic> body,
    String? wire,
  })  : atUtc = atUtc.toUtc(),
        wire = kind == JpEventKind.unknown ? _unknownWire(wire) : kind.wire,
        body = Map<String, dynamic>.unmodifiable(_plainMap(body));

  static String _unknownWire(String? wire) {
    if (wire == null || wire.isEmpty) {
      throw ArgumentError('an unknown event keeps its raw kind name');
    }
    if (JpEventKind.fromWire(wire) != JpEventKind.unknown) {
      throw ArgumentError('$wire is a known kind, not an unknown one');
    }
    return wire;
  }

  /// The kind name as written: [kind]'s own, or the raw name of an unknown kind, kept so sync
  /// and export write the event back unchanged (D3).
  final String wire;

  /// The global id, unique across devices.
  final String eventId;

  /// The device that wrote the event; null on a legacy event, written before event ids.
  final String? deviceId;

  /// The event time. For an attempt or a seed it is the logged instant.
  final DateTime atUtc;
  final JpEventKind kind;

  /// The kind's own fields (see the file comment).
  final Map<String, dynamic> body;

  /// What a later event of the same kind replaces: the item for a note or a Discuss mark, the
  /// one [kLastLessonSubject] for the last lesson, the lesson for a studied mark
  /// ([studiedSubjectOf]). Null for a say-it score and a lesson done, which replace nothing,
  /// and for an unknown kind, whose body this build does not read. An attempt or a seed names
  /// its item but replaces nothing either.
  String? get subject => switch (kind) {
        JpEventKind.lastLesson => kLastLessonSubject,
        JpEventKind.studied => studiedSubjectOf(body),
        JpEventKind.speakScore ||
        JpEventKind.lessonDone ||
        JpEventKind.unknown =>
          null,
        _ => switch (body['itemId']) { final String id => id, _ => null },
      };

  /// The Firestore document form: JSON values only, the event time as UTC ISO 8601. A legacy
  /// event has no `deviceId` field.
  Map<String, dynamic> toFirestore() => {
        'v': kJpEventMapVersion,
        'eventId': eventId,
        if (deviceId != null) 'deviceId': deviceId,
        'atUtc': atUtc.toIso8601String(),
        'kind': wire,
        'body': _plainMap(body),
      };

  /// Reads [toFirestore]'s form. A missing or null `deviceId` reads as a legacy event. A kind
  /// name no kind has reads as [JpEventKind.unknown] and keeps that name ([wire], D3). Throws a
  /// [FormatException] for a missing id, a device id that is not a non-empty string, an
  /// unreadable time, a kind that is not a non-empty string or a body that is not a map.
  /// Fields it does not know, such as a server timestamp a remote adds, are ignored.
  factory JpEvent.fromFirestore(Map<String, dynamic> m) {
    final eventId = m['eventId'];
    final deviceId = m['deviceId'];
    final at = m['atUtc'];
    final body = m['body'];
    final wire = m['kind'];
    if (eventId is! String || eventId.isEmpty) {
      throw const FormatException('jp event: no eventId');
    }
    if (wire is! String || wire.isEmpty) {
      throw FormatException('jp event $eventId: unreadable kind $wire');
    }
    if (deviceId != null && (deviceId is! String || deviceId.isEmpty)) {
      throw FormatException('jp event $eventId: unreadable deviceId $deviceId');
    }
    final atUtc = at is String ? DateTime.tryParse(at) : null;
    if (atUtc == null) {
      throw FormatException('jp event $eventId: unreadable atUtc $at');
    }
    if (body is! Map) {
      throw FormatException('jp event $eventId: the body is not a map');
    }
    return JpEvent(
      eventId: eventId,
      deviceId: deviceId as String?,
      atUtc: atUtc,
      kind: JpEventKind.fromWire(wire),
      wire: wire,
      body: _plainMap(body),
    );
  }

  /// Compares the event id alone: one id is one event on every device (operator ruling,
  /// Checkpoint 2026-11-19). [sameContent] compares every field.
  @override
  bool operator ==(Object other) =>
      other is JpEvent && other.eventId == eventId;

  @override
  int get hashCode => eventId.hashCode;

  /// Whether [other] is this event field for field: id, device, time, kind (its raw name
  /// included) and body.
  bool sameContent(JpEvent other) =>
      other.eventId == eventId &&
      other.deviceId == deviceId &&
      other.atUtc == atUtc &&
      other.kind == kind &&
      other.wire == wire &&
      _canonical(other.body) == _canonical(body);

  @override
  String toString() => 'JpEvent($wire $eventId ${atUtc.toIso8601String()}'
      '${subject == null ? '' : ' $subject'})';
}

/// An event time as every device compares it: whole milliseconds since the epoch. A web
/// DateTime keeps no finer time, so a phone event with microseconds must order the same there.
int eventMs(DateTime t) => t.millisecondsSinceEpoch;

/// The merge order: event time to the millisecond ([eventMs]), then event id. Every device
/// sorts a merged log the same way.
int compareEvents(JpEvent a, JpEvent b) {
  final byTime = eventMs(a.atUtc).compareTo(eventMs(b.atUtc));
  return byTime != 0 ? byTime : a.eventId.compareTo(b.eventId);
}

/// The last-write-wins event per subject among [events] of [kind]: the latest by
/// [compareEvents]. Pure.
Map<String, JpEvent> latestBySubject(
    Iterable<JpEvent> events, JpEventKind kind) {
  final out = <String, JpEvent>{};
  for (final e in events) {
    final s = e.subject;
    if (e.kind != kind || s == null) continue;
    final old = out[s];
    if (old == null || compareEvents(e, old) > 0) out[s] = e;
  }
  return out;
}

/// The last lesson opened, by the latest `last_lesson` event; null when there is none.
String? resolveLastLesson(Iterable<JpEvent> events) =>
    latestBySubject(events, JpEventKind.lastLesson)[kLastLessonSubject]
        ?.body['lessonId'] as String?;

/// The ids of every lesson whose first run ended: each non-empty string `lessonId` of a
/// `lesson_done` event among [events], on any device (PIN-4). An event with no readable id is
/// kept and names none. Pure, and the same in any event order.
Set<String> resolveLessonsDone(Iterable<JpEvent> events) => {
      for (final e in events)
        if (e.kind == JpEventKind.lessonDone)
          if (e.body['lessonId'] case final String id when id.isNotEmpty) id
    };

/// [m] with every nested map typed `Map<String, dynamic>` and every list copied, so a map read
/// back from Firestore or JSON compares and encodes like the one written.
Map<String, dynamic> _plainMap(Map m) =>
    {for (final e in m.entries) e.key as String: _plain(e.value)};

Object? _plain(Object? v) {
  if (v is Map) return _plainMap(v);
  if (v is List) return [for (final x in v) _plain(x)];
  return v;
}

/// A JSON string of [v] with every map's keys sorted, for an order-free comparison.
String _canonical(Object? v) {
  Object? sorted(Object? x) {
    if (x is Map) {
      final keys = x.keys.map((k) => k as String).toList()..sort();
      return {for (final k in keys) k: sorted(x[k])};
    }
    if (x is List) return [for (final y in x) sorted(y)];
    return x;
  }

  return jsonEncode(sorted(v));
}
