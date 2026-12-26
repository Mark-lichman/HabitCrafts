// S9 dead-file counter (docs/standards.md S9,
// docs/plans/2026-12-23-standards-enforcement.md, Task 6).
//
// Lists each hand-written Dart file that no file under `lib/` imports,
// exports or names as a part. Tests and tools are not callers, so a file that
// only a test imports is dead. These are never counted:
//   - `lib/main.dart`, the entry point;
//   - a conditional-import or conditional-export target, because the
//     directive that names it is a caller;
//   - a file listed under "Exemptions" in the S9 section of
//     docs/standards.md, which stays the one home of that list.
//
// The hand-written folders match tool/fence_positive_control.sh, plus the one
// unfenced hand-written file, `lib/flutter_flow/quiet_room.dart`
// (docs/architecture/adopted-files.md, "Hand-written folders").
//
// The check is one step deep: a file counts as live once any `lib/` file
// names it, even if that importer is itself dead.
//
// Prints one repo-relative path per dead file, sorted, then the count on the
// last line, as tool/check_standards_counts.sh expects.
//
// Usage: dart run tool/standards/unreachable.dart [repo root]
// The root defaults to the current folder.

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

const _entryPoint = 'lib/main.dart';

/// The one hand-written file outside a hand-written folder.
const _handWrittenFiles = {'lib/flutter_flow/quiet_room.dart'};

/// True if [path], repo-relative with `/` separators, is hand-written code.
bool _isHandWritten(String path) {
  if (_handWrittenFiles.contains(path)) return true;
  return path.startsWith('lib/custom_code/') ||
      path.startsWith('lib/quiet_room/') ||
      path.startsWith('lib/components/pages/devices_page/') ||
      RegExp(r'^lib/components/pages/quiet_room_[^/]+/').hasMatch(path);
}

/// The repo-relative paths in the S9 exemption list of [standards], the text
/// of docs/standards.md. Each numbered item after `**Exemptions.**` names its
/// file in its first backticked `lib/` path.
///
/// Throws a [StateError] if the doc has no S9 section, so a renamed heading
/// fails the counter instead of dropping every exemption.
Set<String> s9Exemptions(String standards) {
  final lines = standards.replaceAll('\r\n', '\n').split('\n');
  final start = lines.indexWhere((l) => l.startsWith('## S9.'));
  if (start < 0) {
    throw StateError('docs/standards.md has no "## S9." section');
  }
  var end = lines.indexWhere((l) => l.startsWith('## '), start + 1);
  if (end < 0) end = lines.length;

  final exemptions = <String>{};
  var inList = false;
  final item = RegExp(r'^\d+\.\s');
  final path = RegExp(r'`(lib/[^`]+\.dart)`');
  for (final line in lines.sublist(start + 1, end)) {
    if (line.startsWith('**Exemptions.**')) {
      inList = true;
      continue;
    }
    if (!inList || !item.hasMatch(line)) continue;
    final match = path.firstMatch(line);
    if (match != null) exemptions.add(match.group(1)!);
  }
  return exemptions;
}

/// The package name from the `name:` line of [root]'s pubspec.yaml.
String _packageName(String root) {
  final pubspec = File('$root/pubspec.yaml').readAsLinesSync();
  for (final line in pubspec) {
    final match = RegExp(r'^name:\s*(\S+)').firstMatch(line);
    if (match != null) return match.group(1)!;
  }
  throw StateError('$root/pubspec.yaml has no name line');
}

/// Every Dart file under [root]/lib, repo-relative with `/` separators.
List<String> _libDartFiles(String root) {
  final lib = Directory('$root/lib');
  // listSync joins each path onto lib.path, so cutting that prefix leaves the
  // path inside lib/.
  return [
    for (final entity in lib.listSync(recursive: true, followLinks: false))
      if (entity is File && entity.path.endsWith('.dart'))
        'lib${entity.path.substring(lib.path.length).replaceAll('\\', '/')}',
  ];
}

/// The repo-relative `lib/` path [uri] names from [fromPath], or null if it
/// names no file in this package (a `dart:` library or another package).
String? _resolve(String uri, String fromPath, String package) {
  final packagePrefix = 'package:$package/';
  if (uri.startsWith(packagePrefix)) {
    return 'lib/${uri.substring(packagePrefix.length)}';
  }
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.hasScheme) return null;
  // FlutterFlow's root-relative form, `/quiet_room/x.dart`, names lib/.
  if (uri.startsWith('/')) return 'lib$uri';
  final resolved = Uri.parse(fromPath).resolveUri(parsed).path;
  return resolved.startsWith('lib/') ? resolved : null;
}

/// Each URI a directive of [unit] names: the main URI of every import,
/// export and part, and every conditional target.
Iterable<String> _directiveUris(CompilationUnit unit) sync* {
  for (final directive in unit.directives) {
    if (directive is! UriBasedDirective) continue;
    final uri = directive.uri.stringValue;
    if (uri != null) yield uri;
    if (directive is NamespaceDirective) {
      for (final configuration in directive.configurations) {
        final target = configuration.uri.stringValue;
        if (target != null) yield target;
      }
    }
  }
}

/// The hand-written Dart files under [root] that no other `lib/` file names,
/// sorted, minus the entry point and the S9 exemptions.
List<String> unreachableFiles(String root) {
  final exemptions = s9Exemptions(
    File('$root/docs/standards.md').readAsStringSync(),
  );
  final package = _packageName(root);
  final files = _libDartFiles(root);

  final named = <String>{};
  for (final path in files) {
    final unit = parseString(
      content: File('$root/$path').readAsStringSync(),
      path: path,
      throwIfDiagnostics: false,
    ).unit;
    for (final uri in _directiveUris(unit)) {
      final target = _resolve(uri, path, package);
      if (target != null && target != path) named.add(target);
    }
  }

  return [
    for (final path in files)
      if (_isHandWritten(path) &&
          path != _entryPoint &&
          !exemptions.contains(path) &&
          !named.contains(path))
        path,
  ]..sort();
}

/// The counter output: one dead file per line, then the count.
List<String> unreachableReport(String root) {
  final dead = unreachableFiles(root);
  return [...dead, '${dead.length}'];
}

void main(List<String> args) {
  final root = args.isEmpty ? '.' : args.first;
  unreachableReport(root).forEach(stdout.writeln);
}
