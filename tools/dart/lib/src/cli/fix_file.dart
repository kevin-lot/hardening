/// Applies the quick fixes of Hardening to a whole file.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/source_range.dart';

import '../fixes/drop_else.dart';
import '../fixes/order_declarations.dart';
import '../fixes/sort_functions.dart';
import '../fixes/sort_parameters.dart';
import '../generated.dart';
import '../rules/declaration_order.dart';
import '../rules/sorted_functions.dart';
import '../rules/sorted_parameters.dart';
import 'ignores.dart';
import 'sort_file.dart';

/// [source] with the fixes of no_else, declaration_order, sorted_functions,
/// sorted_parameters and sorted_arguments. A generated file stays as it is.
String fixFile(String source, {required String path}) {
  if (isGenerated(content: source, path: path)) return source;
  final dropped = _applyAll(source, _dropElseEdits);
  final ordered = _applyAll(dropped, _orderDeclarationsEdits);
  final sorted = _applyAll(ordered, _sortFunctionsEdits);
  final parameters = _applyAll(sorted, _sortParametersEdits);
  return sortFile(parameters, path: path);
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
    final keyword = statement.elseKeyword;
    if (keyword == null || isIgnored(text, keyword.offset, 'no_else')) continue;
    final edit = dropElseEdit(statement, text);
    if (edit == null) continue;
    chosen.add(edit);
    end = statement.end;
  }
  return chosen;
}

/// The first item of [items] that is not in its place in [sorted].
T? _firstMismatch<T>(List<T> items, List<T> sorted) {
  for (var i = 0; i < items.length; i++) {
    if (items[i] != sorted[i]) return items[i];
  }
  return null;
}

/// The edits that order the declarations of the first container out of order.
/// A move of a type would overlap the edits inside it.
List<(SourceRange, String)> _orderDeclarationsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  for (final container in containers(unit)) {
    final items = declarationsOf(container);
    final ordered = orderedDeclarations(container);
    final first = _firstMismatch(items, ordered);
    if (first == null) continue;
    final name = declarationName(first);
    if (isIgnored(text, name.offset, 'declaration_order')) continue;
    final edits = orderDeclarationsEdits(container, text);
    if (edits != null && edits.isNotEmpty) return edits;
  }
  return [];
}

/// Whether an `ignore` comment keeps the named parameters of [list].
bool _parametersIgnored(FormalParameterList list, String text) {
  final first = _firstMismatch(namedParameters(list), sortedParameters(list));
  final name = first?.name;
  if (name == null) return false;
  return isIgnored(text, name.offset, 'sorted_parameters');
}

/// The edits that sort the functions of the first container out of order.
List<(SourceRange, String)> _sortFunctionsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  for (final container in containers(unit)) {
    final functions = functionsOf(container);
    final first = _firstMismatch(functions, sortedFunctions(functions));
    if (first == null) continue;
    if (isIgnored(text, nameOf(first).offset, 'sorted_functions')) continue;
    final edits = sortFunctionsEdits(container, text);
    if (edits != null && edits.isNotEmpty) return edits;
  }
  return [];
}

/// The edits that sort the named parameters of each list. A list of
/// parameters cannot hold another list of named parameters that moves.
List<(SourceRange, String)> _sortParametersEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final lists = _ParameterLists();
  unit.accept(lists);
  return [
    for (final list in lists.found)
      if (!_parametersIgnored(list, text)) ...?sortParametersEdits(list, text),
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

/// The lists of parameters of a file.
class _ParameterLists extends RecursiveAstVisitor<void> {
  final found = <FormalParameterList>[];

  @override
  void visitFormalParameterList(FormalParameterList node) {
    found.add(node);
    super.visitFormalParameterList(node);
  }
}
