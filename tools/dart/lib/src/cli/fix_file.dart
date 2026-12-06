/// Applies the quick fixes of Hardening to a whole file.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/source_range.dart';

import '../fixes/drop_else.dart';
import '../fixes/order_declarations.dart';
import '../fixes/sort_functions.dart';
import '../generated.dart';
import '../rules/sorted_functions.dart';
import 'sort_file.dart';

/// [source] with the fixes of no_else, declaration_order, sorted_functions and
/// sorted_arguments. A generated file stays as it is.
String fixFile(String source, {required String path}) {
  if (isGenerated(content: source, path: path)) return source;
  final dropped = _applyAll(source, _dropElseEdits);
  final ordered = _applyAll(dropped, _orderDeclarationsEdits);
  final sorted = _applyAll(ordered, _sortFunctionsEdits);
  return sortFile(sorted, path: path);
}

/// Applies the edits of [find] until it finds none: an `else` can hold
/// another `if` with an `else`.
String _applyAll(
  String source,
  List<(SourceRange, String)> Function(String) find,
) {
  var text = source;
  while (true) {
    final edits = find(text)
      ..sort((a, b) => a.$1.offset.compareTo(b.$1.offset));
    if (edits.isEmpty) return text;
    for (final (range, replacement) in edits.reversed) {
      text = text.replaceRange(range.offset, range.end, replacement);
    }
  }
}

/// The edits that remove an `else`, without one inside another.
List<(SourceRange, String)> _dropElseEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final statements = _IfStatements();
  unit.accept(statements);
  final chosen = <(SourceRange, String)>[];
  var end = -1;
  for (final statement in statements.found) {
    if (statement.offset < end) continue;
    final edit = dropElseEdit(statement, text);
    if (edit == null) continue;
    chosen.add(edit);
    end = statement.end;
  }
  return chosen;
}

/// The edits that order the declarations of the file and of each type.
List<(SourceRange, String)> _orderDeclarationsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  return [
    for (final container in containers(unit))
      ...?orderDeclarationsEdits(container, text),
  ];
}

/// The edits that sort the functions of the file and of each type.
List<(SourceRange, String)> _sortFunctionsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  return [
    for (final container in containers(unit))
      ...?sortFunctionsEdits(container, text),
  ];
}

/// The `if` statements of a file, outer ones before the ones inside them.
class _IfStatements extends RecursiveAstVisitor<void> {
  final found = <IfStatement>[];

  @override
  void visitIfStatement(IfStatement node) {
    found.add(node);
    super.visitIfStatement(node);
  }
}
