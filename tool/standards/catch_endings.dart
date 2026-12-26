// S4 catch-endings counter (docs/standards.md S4,
// docs/plans/2026-12-23-standards-enforcement.md, Task 2).
//
// S4 gives every `catch` clause, and every bare `on Type` clause, in
// hand-written code one of three endings: a reportCaught(...) call, a rethrow
// or throw, or a `// quiet:` comment that gives the reason. This script parses
// each Dart file in the hand-written folders with package:analyzer and counts
// the clauses whose body has none of the three.
//
// A clause ends when its body block holds, anywhere inside it but outside a
// nested catch clause, which needs its own ending:
//   - a call whose method name is reportCaught, prefixed or not,
//   - a rethrow, or a throw expression,
//   - a call whose method name is throwWithStackTrace, as in
//     Error.throwWithStackTrace(error, stack), which throws and keeps the stack,
//   - a `// quiet: <reason>` line comment. The reason must not be empty, and a
//     comment before the body's opening brace belongs to the code before it.
//
// Prints one `path:line` per miss, sorted, with the path relative to the root
// and the line of the clause's `catch` or `on` keyword. Then prints the count
// on the last line and exits 0. tool/check_standards_counts.sh reads that
// last line, so this script writes no count of its own.
// Exits 2 with CATCH_ENDINGS_NO_PATH <path> when a named path does not exist,
// and with CATCH_ENDINGS_PARSE_FAILED <path> when a file does not parse, so a
// broken run never prints a count.
//
// Usage: dart run tool/standards/catch_endings.dart [path ...]
// Run it from the repo root. With no path it reads the hand-written folders
// that docs/architecture/adopted-files.md lists (handWrittenRoots below).

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// One catch or bare `on Type` clause with no S4 ending.
class CatchMiss {
  const CatchMiss(this.path, this.line);

  /// The file, relative to the root, with `/` separators.
  final String path;

  /// The 1-based line of the clause's `catch` or `on` keyword.
  final int line;

  @override
  String toString() => '$path:$line';
}

/// The hand-written folders and files of docs/architecture/adopted-files.md
/// that exist under [root], relative to it.
///
/// These are the fenced folders, the same list the fence scripts build, plus
/// `lib/flutter_flow/quiet_room.dart`, the one hand-written file the fence
/// does not cover.
List<String> handWrittenRoots(String root) {
  final roots = <String>['lib/custom_code'];
  final pages = Directory('$root/lib/components/pages');
  if (pages.existsSync()) {
    final screens = pages
        .listSync()
        .whereType<Directory>()
        .map((d) => _lastSegment(d.path))
        .where((name) => name.startsWith('quiet_room_'))
        .toList()
      ..sort();
    roots.addAll(screens.map((name) => 'lib/components/pages/$name'));
  }
  roots.addAll(const [
    'lib/components/pages/devices_page',
    'lib/quiet_room',
    'lib/flutter_flow/quiet_room.dart',
  ]);
  return roots
      .where((p) =>
          FileSystemEntity.typeSync('$root/$p') !=
          FileSystemEntityType.notFound)
      .toList();
}

/// The clauses in [source] with no S4 ending, in source order.
///
/// Throws a [FormatException] naming [path] when [source] does not parse,
/// because a parse with errors can drop or invent clauses.
List<CatchMiss> catchMissesInSource(String source, {required String path}) {
  final result = parseString(
    content: source,
    path: path,
    throwIfDiagnostics: false,
  );
  if (result.errors.isNotEmpty) {
    final first = result.errors.first;
    final line = result.lineInfo.getLocation(first.offset).lineNumber;
    throw FormatException('$path:$line ${first.message}');
  }
  final clauses = <CatchClause>[];
  result.unit.accept(_CatchCollector(clauses));
  return [
    for (final clause in clauses)
      if (!_hasEnding(clause.body))
        CatchMiss(path, result.lineInfo.getLocation(clause.offset).lineNumber),
  ];
}

/// Counts the misses under [args], or under [handWrittenRoots] when [args] is
/// empty, and writes the report to [out]. Paths are relative to [root].
///
/// Returns 0 after a full report, or 2 when a path is missing, no Dart file
/// is found, or a file does not parse. A count is printed only when files
/// were read, so a run from the wrong folder cannot report a false 0.
int runCatchEndings(List<String> args, StringSink out, {String root = '.'}) {
  final roots = args.isEmpty ? handWrittenRoots(root) : args;
  final files = <String>{};
  for (final rel in roots) {
    final path = _normalize(rel);
    final type = FileSystemEntity.typeSync('$root/$path');
    if (type == FileSystemEntityType.file) {
      if (path.endsWith('.dart')) files.add(path);
    } else if (type == FileSystemEntityType.directory) {
      // listSync names each entry with the folder path it was given as its
      // prefix, so cutting that prefix leaves the part below the folder.
      final dir = '$root/$path';
      final base = _normalize(dir);
      for (final entity
          in Directory(dir).listSync(recursive: true, followLinks: false)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        files.add('$path${_normalize(entity.path).substring(base.length)}');
      }
    } else {
      out.writeln('CATCH_ENDINGS_NO_PATH $path');
      return 2;
    }
  }
  if (files.isEmpty) {
    out.writeln('CATCH_ENDINGS_NO_FILES');
    return 2;
  }

  final misses = <CatchMiss>[];
  for (final path in files.toList()..sort()) {
    final source = File('$root/$path').readAsStringSync();
    try {
      misses.addAll(catchMissesInSource(source, path: path));
    } on FormatException catch (e) {
      out.writeln('CATCH_ENDINGS_PARSE_FAILED $path: ${e.message}');
      return 2;
    }
  }
  misses.sort((a, b) {
    final byPath = a.path.compareTo(b.path);
    return byPath != 0 ? byPath : a.line.compareTo(b.line);
  });
  for (final miss in misses) {
    out.writeln(miss);
  }
  out.writeln(misses.length);
  return 0;
}

void main(List<String> args) {
  exitCode = runCatchEndings(args, stdout);
}

String _normalize(String path) {
  var p = path.replaceAll('\\', '/');
  while (p.endsWith('/')) {
    p = p.substring(0, p.length - 1);
  }
  if (p.startsWith('./')) p = p.substring(2);
  return p;
}

String _lastSegment(String path) => _normalize(path).split('/').last;

final _quiet = RegExp(r'^//\s*quiet:\s*\S');

/// Whether [body] holds a reportCaught call, a rethrow, a throw, a
/// throwWithStackTrace call, or a `// quiet: <reason>` comment.
///
/// An ending inside a nested catch clause belongs to that clause, so it does
/// not end the clause around it.
bool _hasEnding(Block body) {
  final finder = _EndingFinder();
  body.accept(finder);
  if (finder.found) return true;
  final nested = <CatchClause>[];
  body.accept(_CatchCollector(nested));
  bool inNested(int offset) => nested.any((clause) =>
      offset > clause.body.leftBracket.offset &&
      offset < clause.body.rightBracket.offset);
  // Comments ride on the token after them, so start after the opening brace
  // and stop at the closing brace, whose comments are the body's last lines.
  Token? token = body.leftBracket.next;
  while (token != null) {
    Token? comment = token.precedingComments;
    while (comment != null) {
      if (_quiet.hasMatch(comment.lexeme) && !inNested(comment.offset)) {
        return true;
      }
      comment = comment.next;
    }
    if (identical(token, body.rightBracket)) break;
    token = token.next;
  }
  return false;
}

class _CatchCollector extends RecursiveAstVisitor<void> {
  _CatchCollector(this.clauses);

  final List<CatchClause> clauses;

  @override
  void visitCatchClause(CatchClause node) {
    clauses.add(node);
    super.visitCatchClause(node);
  }
}

class _EndingFinder extends RecursiveAstVisitor<void> {
  bool found = false;

  // A nested catch clause has its own ending, so the search stops at it.
  @override
  void visitCatchClause(CatchClause node) {}

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (name == 'reportCaught' || name == 'throwWithStackTrace') found = true;
    super.visitMethodInvocation(node);
  }

  @override
  void visitRethrowExpression(RethrowExpression node) {
    found = true;
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    found = true;
    super.visitThrowExpression(node);
  }
}
