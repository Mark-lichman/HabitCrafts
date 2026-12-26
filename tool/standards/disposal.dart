// S6 disposal counter (docs/standards.md S6, plan 2026-12-23 Task 3).
//
// For each class or mixin field of type ValueNotifier, TextEditingController,
// AnimationController, FocusNode or StreamController, it counts one miss when
// the same class has no `.dispose()` or `.close()` call on that field. These
// five types are the full set: StreamSubscription stays with the
// `cancel_subscriptions` lint.
//
// S6 says every widget owns what it creates, so only fields the class creates
// count. A field the constructor receives is skipped: a `this.x` or `super.x`
// parameter, or an initializer-list entry set to a constructor parameter
// (`: _x = x`). Its creator disposes it, and a second dispose here is a bug.
// A field created in a field initializer, initState or any method still counts.
//
// A field's type is its declared type, or for an untyped field the class its
// initializer constructs (`final text = TextEditingController();`). A call
// counts as disposal when its target is the field by name, as `field`,
// `this.field`, `field?`, `field!`, `(field)` or a `field..` cascade, or when
// its target is the variable of a for-in loop over a list or set literal that
// names the field (`for (final c in [_a, _b]) c.dispose();`). The parse is
// syntax only, so a field released through any other route, such as a list
// field, a helper or another class, still counts as a miss.
//
// It parses each Dart file under the hand-written folders (the same folders
// tool/fence_positive_control.sh fences) with package:analyzer. It prints one
// `<file>:<line> <type> <field>` line per miss, then the count on the last line,
// as tool/check_standards_counts.sh reads it.
//
// Usage, from the repo root:
//   dart run tool/standards/disposal.dart [folder ...]
// Each folder is relative to the current directory. With no folder, it scans
// the hand-written folders.

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// The owned types whose fields must be disposed or closed.
const Set<String> ownedTypes = {
  'ValueNotifier',
  'TextEditingController',
  'AnimationController',
  'FocusNode',
  'StreamController',
};

/// The method names that release an owned field.
const Set<String> releaseMethods = {'dispose', 'close'};

/// One owned field that its class never disposes or closes.
class DisposalMiss {
  const DisposalMiss(this.path, this.line, this.type, this.field);

  final String path;
  final int line;
  final String type;
  final String field;

  @override
  String toString() => '$path:$line $type $field';
}

/// Returns the misses in one Dart [source], in source order.
///
/// [path] only labels each miss. A file with syntax errors still parses as
/// far as the parser can recover.
List<DisposalMiss> findDisposalMisses(String source, {required String path}) {
  final result = parseString(content: source, throwIfDiagnostics: false);
  final collector = _FieldCollector();
  result.unit.accept(collector);

  final misses = <DisposalMiss>[];
  for (final owned in collector.fields) {
    if (_passedIn(owned.owner).contains(owned.name)) continue;
    final released = _ReleaseFinder();
    owned.owner.accept(released);
    if (released.names.contains(owned.name)) continue;
    final line = result.lineInfo.getLocation(owned.offset).lineNumber;
    misses.add(DisposalMiss(path, line, owned.type, owned.name));
  }
  return misses;
}

/// The hand-written folders under [root] that exist, as paths relative to it.
///
/// The list matches the fenced folders in tool/fence_positive_control.sh.
List<String> handWrittenFolders(String root) {
  final folders = <String>[];
  void addIfDir(String relative) {
    if (Directory('$root/$relative').existsSync()) folders.add(relative);
  }

  addIfDir('lib/custom_code');
  final pages = Directory('$root/lib/components/pages');
  if (pages.existsSync()) {
    final names = pages
        .listSync()
        .whereType<Directory>()
        .map((d) => _baseName(d.path))
        .where((n) => n.startsWith('quiet_room_'))
        .toList()
      ..sort();
    for (final n in names) {
      folders.add('lib/components/pages/$n');
    }
  }
  addIfDir('lib/components/pages/devices_page');
  addIfDir('lib/quiet_room');
  return folders;
}

/// Scans every `.dart` file under [folders] (relative to [root]), passes one
/// line per miss and then the count to [out], and returns the count.
///
/// A folder that does not exist is skipped. Files are read in sorted path
/// order, so the output is the same on every platform.
int countDisposalMisses(
  String root,
  List<String> folders,
  void Function(String line) out,
) {
  final files = <String>[];
  for (final folder in folders) {
    final dir = Directory('$root/$folder');
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final relative = entity.path
          .substring(root.length)
          .replaceAll(r'\', '/')
          .replaceFirst(RegExp('^/+'), '');
      files.add(relative);
    }
  }
  files.sort();

  var count = 0;
  for (final relative in files) {
    final source = File('$root/$relative').readAsStringSync();
    for (final miss in findDisposalMisses(source, path: relative)) {
      out(miss.toString());
      count++;
    }
  }
  out('$count');
  return count;
}

void main(List<String> args) {
  final root = Directory.current.path;
  final folders = args.isEmpty ? handWrittenFolders(root) : args;
  countDisposalMisses(root, folders, stdout.writeln);
}

String _baseName(String path) =>
    path.replaceAll(r'\', '/').split('/').where((s) => s.isNotEmpty).last;

class _OwnedField {
  _OwnedField(this.owner, this.name, this.type, this.offset);

  final AstNode owner;
  final String name;
  final String type;
  final int offset;
}

/// Collects every class or mixin field whose type is an owned type.
class _FieldCollector extends RecursiveAstVisitor<void> {
  final List<_OwnedField> fields = [];

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    final owner = node.thisOrAncestorMatching(
      (n) => n is ClassDeclaration || n is MixinDeclaration,
    );
    if (owner != null) {
      final declared = _typeName(node.fields.type);
      for (final variable in node.fields.variables) {
        final type = declared ?? _constructedType(variable.initializer);
        if (type != null && ownedTypes.contains(type)) {
          fields.add(
            _OwnedField(owner, variable.name.lexeme, type, variable.offset),
          );
        }
      }
    }
    super.visitFieldDeclaration(node);
  }
}

/// Collects the names of the fields a `.dispose()` or `.close()` call targets.
class _ReleaseFinder extends RecursiveAstVisitor<void> {
  final Set<String> names = {};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (releaseMethods.contains(node.methodName.name)) {
      final target = node.realTarget;
      final name = _fieldName(target);
      if (name != null) names.add(name);
      if (target is SimpleIdentifier) names.addAll(_loopFields(node, target));
    }
    super.visitMethodInvocation(node);
  }
}

/// The fields of [owner] that a constructor receives rather than creates.
///
/// A field counts as received when a constructor of [owner] names it in a
/// `this.x` or `super.x` parameter, or sets it in an initializer list to one
/// of that constructor's parameters (`: _x = x`, also `(x)` or `x!`). A field
/// set from any other expression, such as `: _x = x ?? StreamController()`,
/// is one the class may create, so it is not in the set.
Set<String> _passedIn(AstNode owner) {
  final names = <String>{};
  final finder = _ConstructorFinder(owner);
  owner.accept(finder);
  for (final member in finder.constructors) {
    final params = <String>{};
    for (final p in member.parameters.parameters) {
      final name = p.name?.lexeme;
      if (name == null) continue;
      if (p is FieldFormalParameter || p is SuperFormalParameter) {
        names.add(name);
      } else {
        params.add(name);
      }
    }
    for (final init in member.initializers) {
      if (init is! ConstructorFieldInitializer) continue;
      final source = _fieldName(init.expression);
      if (source != null &&
          init.expression is! PropertyAccess &&
          params.contains(source)) {
        names.add(init.fieldName.name);
      }
    }
  }
  return names;
}

/// Collects the constructors declared directly in [owner], not in a class
/// nested inside it.
class _ConstructorFinder extends RecursiveAstVisitor<void> {
  _ConstructorFinder(this.owner);

  final AstNode owner;
  final List<ConstructorDeclaration> constructors = [];

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final enclosing = node.thisOrAncestorMatching(
      (n) => n is ClassDeclaration || n is MixinDeclaration,
    );
    if (identical(enclosing, owner)) constructors.add(node);
    super.visitConstructorDeclaration(node);
  }
}

/// The fields a for-in loop over a list or set literal binds to [variable],
/// when [call] sits inside that loop: `for (final c in [_a, _b]) c.dispose();`
/// releases `_a` and `_b`. A spread element names no single field, so it is
/// skipped.
List<String> _loopFields(AstNode call, SimpleIdentifier variable) {
  for (AstNode? n = call.parent; n != null; n = n.parent) {
    if (n is! ForStatement) continue;
    final parts = n.forLoopParts;
    if (parts is! ForEachPartsWithDeclaration ||
        parts.loopVariable.name.lexeme != variable.name) {
      continue;
    }
    final iterable = parts.iterable;
    final elements = iterable is ListLiteral
        ? iterable.elements
        : iterable is SetOrMapLiteral
            ? iterable.elements
            : null;
    if (elements == null) return const [];
    return [
      for (final e in elements)
        if (e is Expression && _fieldName(e) != null) _fieldName(e)!,
    ];
  }
  return const [];
}

/// The name a type annotation names, without type arguments or prefix.
String? _typeName(TypeAnnotation? type) =>
    type is NamedType ? type.name.lexeme : null;

/// The class an untyped field's initializer constructs, if it reads as one.
///
/// Without resolution `TextEditingController()` parses as a method call, and
/// `StreamController.broadcast()` as a call on the class name.
String? _constructedType(Expression? initializer) {
  final e = initializer;
  if (e is InstanceCreationExpression) {
    return e.constructorName.type.name.lexeme;
  }
  if (e is CascadeExpression) return _constructedType(e.target);
  if (e is MethodInvocation) {
    final target = e.target;
    if (target == null) return e.methodName.name;
    if (target is SimpleIdentifier) return target.name;
  }
  return null;
}

/// The field name a release call's target names: `field`, `this.field`,
/// `(field)` or `field!`.
String? _fieldName(Expression? target) {
  if (target is SimpleIdentifier) return target.name;
  if (target is PropertyAccess && target.realTarget is ThisExpression) {
    return target.propertyName.name;
  }
  if (target is ParenthesizedExpression) return _fieldName(target.expression);
  if (target is PostfixExpression && target.operator.lexeme == '!') {
    return _fieldName(target.operand);
  }
  return null;
}
