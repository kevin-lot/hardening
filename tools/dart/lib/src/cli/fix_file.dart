/// Applies the quick fixes of Hardening to a whole file.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../edit.dart';
import '../fixes/cut_comment.dart';
import '../fixes/drop_else.dart';
import '../fixes/order_declarations.dart';
import '../fixes/sort_functions.dart';
import '../fixes/sort_parameters.dart';
import '../fixes/sort_shows.dart';
import '../fixes/split_import.dart';
import '../fixes/write_function_body.dart';
import '../fixes/write_last_comma.dart';
import '../generated.dart';
import '../rules/declaration_order.dart';
import '../rules/function_body.dart';
import '../rules/short_comments.dart';
import '../rules/sorted_functions.dart';
import '../rules/sorted_parameters.dart';
import '../shows.dart';
import 'ignores.dart';
import 'sort_file.dart';

/// The bodies of the functions of a file, outer ones before the ones inside
/// them.
class _FunctionBodies extends RecursiveAstVisitor<void> {
  final found = <FunctionBody>[];

  @override
  void visitBlockFunctionBody(BlockFunctionBody node) {
    found.add(node);
    super.visitBlockFunctionBody(node);
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    found.add(node);
    super.visitExpressionFunctionBody(node);
  }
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

/// [source] with the fixes of [rules], or with each fix of the folder `fixes`
/// when it is null. A generated file stays as it is.
String fixFile(
  String source, {
  required String path,
  Set<String>? rules,
}) {
  if (isGenerated(content: source, path: path)) return source;
  bool runs(String rule) {
    return rules == null || rules.contains(rule);
  }

  var text = source;
  if (runs('one_import')) {
    text = _applyAll(text, _splitImportEdits);
  }
  if (runs('sorted_shows')) {
    text = _applyAll(text, _sortShowsEdits);
  }
  if (runs('no_else')) {
    text = _applyAll(text, _dropElseEdits);
  }
  if (runs('function_body')) {
    text = _applyAll(text, _functionBodyEdits);
  }
  if (runs('declaration_order')) {
    text = _applyAll(text, _orderDeclarationsEdits);
  }
  if (runs('sorted_functions')) {
    text = _applyAll(text, _sortFunctionsEdits);
  }
  if (runs('sorted_parameters')) {
    text = _applyAll(text, _sortParametersEdits);
  }
  if (runs('sorted_arguments')) {
    text = sortFile(text, path: path);
  }
  if (runs('short_comments')) {
    text = _applyAll(text, _cutCommentEdits);
  }
  if (runs('one_argument_per_line')) {
    text = _applyAll(text, _ifBlockEdits);
    text = _applyAll(text, _lastCommaEdits);
  }
  return text;
}

/// Applies the edits of [find] until it finds none: an `else` can hold
/// another `if` with an `else`.
String _applyAll(
  String source,
  List<Edit> Function(String) find,
) {
  var text = source;
  while (true) {
    final edits = find(text)..sort((a, b) => a.range.offset.compareTo(b.range.offset));
    if (edits.isEmpty) return text;
    for (final Edit(:range, text: replacement) in edits.reversed) {
      text = text.replaceRange(range.offset, range.end, replacement);
    }
  }
}

/// The edits that cut the comments that are too wide.
List<Edit> _cutCommentEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  return [
    for (final block in commentBlocks(unit.beginToken, unit.lineInfo))
      if (!isIgnored(
        offset: block.first.offset,
        rule: 'short_comments',
        text: text,
      ))
        ?cutCommentEdit(block, text),
  ];
}

/// The edits that remove an `else`, without one inside another.
List<Edit> _dropElseEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final statements = _IfStatements();
  unit.accept(statements);
  final chosen = <Edit>[];
  var end = -1;
  for (final statement in statements.found) {
    if (statement.offset < end) continue;
    final keyword = statement.elseKeyword;
    if (keyword == null ||
        isIgnored(
          offset: keyword.offset,
          rule: 'no_else',
          text: text,
        )) {
      continue;
    }
    final edit = dropElseEdit(statement, text);
    if (edit == null) continue;
    chosen.add(edit);
    end = statement.end;
  }
  return chosen;
}

/// The first item of [items] that is not in its place in [sorted].
T? _firstMismatch<T>({
  required List<T> items,
  required List<T> sorted,
}) {
  for (var i = 0; i < items.length; i++) {
    if (items[i] != sorted[i]) return items[i];
  }
  return null;
}

/// The edits that write the form of the functions, without one inside another.
List<Edit> _functionBodyEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final bodies = _FunctionBodies();
  unit.accept(bodies);
  final chosen = <Edit>[];
  var end = -1;
  for (final body in bodies.found) {
    if (body.offset < end) continue;
    if (isIgnored(
      offset: formToken(body).offset,
      rule: 'function_body',
      text: text,
    )) {
      continue;
    }
    final edits = functionBodyEdits(body, text);
    if (edits.isEmpty) continue;
    chosen.addAll(edits);
    end = body.end;
  }
  return chosen;
}

/// The edits that put the statement of an `if` in a block, when its lists go on more lines.
List<Edit> _ifBlockEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final statements = _IfStatements();
  unit.accept(statements);
  return [
    for (final statement in statements.found)
      if (!isIgnored(
        offset: statement.offset,
        rule: 'one_argument_per_line',
        text: text,
      ))
        ...ifBlockEdits(statement),
  ];
}

/// The edits that put or remove the comma at the end of a list.
List<Edit> _lastCommaEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final lists = CommaLists();
  unit.accept(lists);
  return [
    for (final list in lists.found)
      if (!isIgnored(
        offset: list.offset,
        rule: 'one_argument_per_line',
        text: text,
      ))
        ?lastCommaEdit(list, text),
  ];
}

/// The edits that order the declarations of the first container out of order.
/// A move of a type would overlap the edits inside it.
List<Edit> _orderDeclarationsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  for (final container in containers(unit)) {
    final items = declarationsOf(container);
    final ordered = orderedDeclarations(container);
    final first = _firstMismatch(items: items, sorted: ordered);
    if (first == null) continue;
    final name = declarationName(first);
    if (isIgnored(
      offset: name.offset,
      rule: 'declaration_order',
      text: text,
    )) {
      continue;
    }
    final edits = orderDeclarationsEdits(container, text);
    if (edits != null && edits.isNotEmpty) return edits;
  }
  return [];
}

/// Whether an `ignore` comment keeps the named parameters of [list].
bool _parametersIgnored(
  FormalParameterList list,
  String text,
) {
  final first = _firstMismatch(
    items: namedParameters(list),
    sorted: sortedParameters(list),
  );
  final name = first?.name;
  if (name == null) return false;
  return isIgnored(
    offset: name.offset,
    rule: 'sorted_parameters',
    text: text,
  );
}

/// Whether an `ignore` comment keeps the order of the names of [group].
bool _showsIgnored(
  List<NamespaceDirective> group,
  String text,
) {
  final names = [for (final directive in group) ...shownNames(directive)];
  final first = _firstMismatch(items: names, sorted: sortedNames(names));
  if (first == null) return false;
  return isIgnored(
    offset: first.offset,
    rule: 'sorted_shows',
    text: text,
  );
}

/// The edits that sort the functions of the first container out of order.
List<Edit> _sortFunctionsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  for (final container in containers(unit)) {
    final functions = functionsOf(container);
    final first = _firstMismatch(
      items: functions,
      sorted: sortedFunctions(functions),
    );
    if (first == null) continue;
    if (isIgnored(
      offset: nameOf(first).offset,
      rule: 'sorted_functions',
      text: text,
    )) {
      continue;
    }
    final edits = sortFunctionsEdits(container, text);
    if (edits != null && edits.isNotEmpty) return edits;
  }
  return [];
}

/// The edits that sort the named parameters of each list. A list of
/// parameters cannot hold another list of named parameters that moves.
List<Edit> _sortParametersEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final lists = _ParameterLists();
  unit.accept(lists);
  return [
    for (final list in lists.found)
      if (!_parametersIgnored(list, text)) ...?sortParametersEdits(list, text),
  ];
}

/// The edits that sort the imports of each library by name.
List<Edit> _sortShowsEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  return [
    for (final group in showGroups(unit))
      if (!_showsIgnored(group, text)) ...?sortShowsEdits(group, text),
  ];
}

/// The edits that write one directive for each name of a `show`.
List<Edit> _splitImportEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  return [
    for (final directive in unit.directives.whereType<NamespaceDirective>())
      if (!isIgnored(
        offset: directive.firstTokenAfterCommentAndMetadata.offset,
        rule: 'one_import',
        text: text,
      ))
        ?splitImportEdit(directive, text),
  ];
}
