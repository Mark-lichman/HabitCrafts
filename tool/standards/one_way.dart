// The S13 counter: one loader per asset, one placement for shared code
// (docs/standards.md S13; docs/plans/2026-12-23-standards-enforcement.md,
// Task 4).
//
// It counts two things in the Dart under lib/, each a ratchet that
// tool/check_standards_counts.sh compares with tool/standards_counts.txt:
//
//   asset-decodes   (D9) A call to `readFile`, `readSample` or `rootBundle.loadString` whose
//                   arguments name a lesson, grammar or lean file, outside the one loader of each
//                   ([kOneLoaderFiles]). An argument names such a file when it is a string that
//                   ends in jp_lessons.json, jp_grammar.json or lean.json, or an identifier
//                   declared in lib/ with such a string, or an identifier named like
//                   kCourseLessonsFile, kCourseGrammarFile or kSheetLeanFile.
//   screen-imports  (D3) An `import` in lib/quiet_room/ whose target, or any of its conditional
//                   targets, sits under lib/components/pages/quiet_room_*. Shared code lives in
//                   lib/quiet_room/ and does not reach back into a screen folder. The target
//                   may be written as a `package:` URI of this app, as a URI that starts
//                   with `/` (read from lib/), or as a path relative to the importing file.
//
// Usage, from the repo root:
//   dart run tool/standards/one_way.dart                  both checks: each site and each count,
//                                                         every line led by its check name
//   dart run tool/standards/one_way.dart asset-decodes    one `file:line` per site, then the count
//   dart run tool/standards/one_way.dart screen-imports   the same for the imports
// An unknown check name exits 2.

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

/// The one loader of each lesson, grammar and lean file. A decode here is the loader itself.
const List<String> kOneLoaderFiles = [
  'lib/quiet_room/lesson_catalog.dart',
  // The one lean-file parser: loadLessonSheets reads kCourseLeanFile (plan assumption A3).
  'lib/quiet_room/lessons/lesson_builder.dart',
];

/// The check names, in report order.
const String kAssetDecodes = 'asset-decodes';
const String kScreenImports = 'screen-imports';

/// The calls that read an asset file.
const Set<String> _readCalls = {'readFile', 'readSample'};

/// A string that names a lesson, grammar or lean file.
final RegExp _lessonFileString = RegExp(r'(jp_lessons|jp_grammar|lean)\.json$');

/// A constant named for a lesson, grammar or lean file, such as kCourseLessonsFile.
final RegExp _lessonFileName = RegExp(r'^k\w*(Lessons?|Grammar|Lean)\w*File$');

/// A target path under a screen folder.
final RegExp _screenFolder = RegExp(r'^lib/components/pages/quiet_room_[^/]+/');

/// One counted site.
class Site {
  const Site(this.path, this.line);

  /// The repo-relative path, with forward slashes.
  final String path;
  final int line;

  @override
  String toString() => '$path:$line';
}

/// A bad command line. main prints it and exits 2.
class UsageError implements Exception {
  const UsageError(this.message);
  final String message;

  @override
  String toString() => message;
}

class _Parsed {
  _Parsed(this.path, this.unit, this.lines);
  final String path;
  final CompilationUnit unit;
  final LineInfo lines;

  int lineOf(AstNode node) => lines.getLocation(node.offset).lineNumber;
}

List<_Parsed> _parseAll(Map<String, String> sources) {
  final paths = sources.keys.toList()..sort();
  return [
    for (final path in paths)
      () {
        final result = parseString(
            content: sources[path]!, path: path, throwIfDiagnostics: false);
        return _Parsed(path, result.unit, result.lineInfo);
      }(),
  ];
}

/// The string pieces of [node] that a literal spells out, interpolations skipped.
Iterable<String> _stringPieces(AstNode node) {
  final pieces = <String>[];
  node.accept(_StringPieces(pieces));
  return pieces;
}

class _StringPieces extends RecursiveAstVisitor<void> {
  _StringPieces(this.pieces);
  final List<String> pieces;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) =>
      pieces.add(node.value);

  @override
  void visitInterpolationString(InterpolationString node) =>
      pieces.add(node.value);
}

bool _namesLessonFile(AstNode node) =>
    _stringPieces(node).any(_lessonFileString.hasMatch);

/// The variable names declared with a string that names a lesson, grammar or lean file.
class _LessonFileNames extends RecursiveAstVisitor<void> {
  final Set<String> names = {};

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final init = node.initializer;
    if (init is StringLiteral && _namesLessonFile(init)) {
      names.add(node.name.lexeme);
    }
    super.visitVariableDeclaration(node);
  }
}

class _Identifiers extends RecursiveAstVisitor<void> {
  final Set<String> names = {};

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => names.add(node.name);
}

class _Decodes extends RecursiveAstVisitor<void> {
  _Decodes(this.file, this.fileNames, this.sites);
  final _Parsed file;
  final Set<String> fileNames;
  final List<Site> sites;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_isRead(node) && node.argumentList.arguments.any(_namesFile)) {
      sites.add(Site(file.path, file.lineOf(node)));
    }
    super.visitMethodInvocation(node);
  }

  bool _isRead(MethodInvocation node) {
    final name = node.methodName.name;
    if (_readCalls.contains(name)) return true;
    if (name != 'loadString') return false;
    final target = node.target;
    return target != null &&
        RegExp(r'(^|\.)rootBundle$').hasMatch(target.toSource());
  }

  bool _namesFile(AstNode arg) {
    if (_namesLessonFile(arg)) return true;
    final ids = _Identifiers();
    arg.accept(ids);
    return ids.names
        .any((n) => fileNames.contains(n) || _lessonFileName.hasMatch(n));
  }
}

/// The D9 sites in [sources], a map from repo-relative path to Dart source.
List<Site> assetDecodes(Map<String, String> sources) {
  final parsed = _parseAll(sources);
  final declared = _LessonFileNames();
  for (final file in parsed) {
    file.unit.accept(declared);
  }
  final sites = <Site>[];
  for (final file in parsed) {
    if (kOneLoaderFiles.contains(file.path)) continue;
    file.unit.accept(_Decodes(file, declared.names, sites));
  }
  return sites;
}

/// The repo-relative target of [uri] imported from [from], or null outside [package].
String? _target(String from, String uri, String package) {
  if (uri.startsWith('package:')) {
    final prefix = 'package:$package/';
    return uri.startsWith(prefix)
        ? 'lib/${uri.substring(prefix.length)}'
        : null;
  }
  if (uri.contains(':')) return null;
  // A URI that starts with `/` starts at lib/, the package root of a file under lib/, and a
  // `..` in it does not climb above lib/. Any other URI starts at the folder of [from].
  final rooted = uri.startsWith('/');
  final parts = rooted ? ['lib'] : (from.split('/')..removeLast());
  final floor = rooted ? 1 : 0;
  for (final part in uri.split('/')) {
    if (part == '.' || part.isEmpty) continue;
    if (part == '..') {
      if (parts.length > floor) parts.removeLast();
    } else {
      parts.add(part);
    }
  }
  return parts.join('/');
}

/// The D3 sites in [sources]: imports in lib/quiet_room/ of a screen folder under [package].
List<Site> screenImports(Map<String, String> sources,
    {required String package}) {
  final sites = <Site>[];
  for (final file in _parseAll(sources)) {
    if (!file.path.startsWith('lib/quiet_room/')) continue;
    for (final directive in file.unit.directives.whereType<ImportDirective>()) {
      final uris = [
        directive.uri.stringValue,
        for (final c in directive.configurations) c.uri.stringValue,
      ];
      final hit = uris.any((uri) {
        if (uri == null) return false;
        final target = _target(file.path, uri, package);
        return target != null && _screenFolder.hasMatch(target);
      });
      if (hit) sites.add(Site(file.path, file.lineOf(directive)));
    }
  }
  return sites;
}

/// Every .dart file under [root]/lib, keyed by repo-relative path with forward slashes.
Map<String, String> readLibSources(String root) {
  final lib = Directory('$root/lib');
  final base = root.replaceAll('\\', '/').replaceFirst(RegExp(r'/+$'), '');
  final sources = <String, String>{};
  for (final entity in lib.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll('\\', '/');
    sources[path.substring(base.length + 1)] = entity.readAsStringSync();
  }
  return sources;
}

/// The package name from [root]/pubspec.yaml.
String packageName(String root) {
  final match = RegExp(r'^name:\s*(\S+)', multiLine: true)
      .firstMatch(File('$root/pubspec.yaml').readAsStringSync());
  if (match == null) throw UsageError('$root/pubspec.yaml has no name');
  return match.group(1)!;
}

/// The report lines for [args] over the tree at [root]. See the file header.
List<String> oneWayReport(String root, List<String> args) {
  if (args.length > 1) {
    throw const UsageError(
        'usage: one_way.dart [$kAssetDecodes|$kScreenImports]');
  }
  final sources = readLibSources(root);
  List<Site> run(String check) => switch (check) {
        kAssetDecodes => assetDecodes(sources),
        kScreenImports => screenImports(sources, package: packageName(root)),
        _ => throw UsageError(
            'unknown check "$check": use $kAssetDecodes or $kScreenImports'),
      };
  if (args.length == 1) {
    final sites = run(args.single);
    return [for (final s in sites) '$s', '${sites.length}'];
  }
  return [
    for (final check in const [kAssetDecodes, kScreenImports])
      ...() {
        final sites = run(check);
        return [for (final s in sites) '$check $s', '$check ${sites.length}'];
      }(),
  ];
}

void main(List<String> args) {
  try {
    oneWayReport(Directory.current.path, args).forEach(stdout.writeln);
  } on UsageError catch (e) {
    stderr.writeln(e);
    exitCode = 2;
  }
}
