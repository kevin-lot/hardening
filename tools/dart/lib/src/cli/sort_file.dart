/// Sorts the named arguments of a whole file, as the quick fix does.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/source_range.dart';

import '../fixes/sort_arguments.dart';
import '../generated.dart';
import '../rules/sorted_arguments.dart';
import 'ignores.dart';

/// [source], the file at [path], with the named arguments of each list
/// sorted. A generated file stays as it is.
String sortFile(String source, {required String path}) {
  if (isGenerated(content: source, path: path)) return source;
  var text = source;
  // An argument can hold a list of its own: edit the outer lists first,
  // then parse again for the lists inside.
  while (true) {
    final edits = _outermostEdits(text);
    if (edits.isEmpty) return text;
    for (final (range, replacement) in edits.reversed) {
      text = text.replaceRange(range.offset, range.end, replacement);
    }
  }
}

/// Whether an `ignore` comment keeps the named arguments of [list].
bool _ignored(ArgumentList list, String text) {
  final named = namedArguments(list);
  final sorted = sortedArguments(list);
  for (var i = 0; i < named.length; i++) {
    if (named[i] == sorted[i]) continue;
    return isIgnored(text, named[i].name.offset, 'sorted_arguments');
  }
  return false;
}

/// The edits of the lists to sort, without one inside another.
List<(SourceRange, String)> _outermostEdits(String text) {
  final unit = parseString(content: text, throwIfDiagnostics: false).unit;
  final lists = _Lists();
  unit.accept(lists);
  final chosen = <(SourceRange, String)>[];
  var end = -1;
  for (final list in lists.found) {
    if (list.offset < end) continue;
    if (_ignored(list, text)) continue;
    final edits = sortEdits(list, text);
    if (edits == null || edits.isEmpty) continue;
    chosen.addAll(edits);
    end = list.end;
  }
  return chosen;
}

/// The argument lists of a file, outer ones before the lists inside them.
class _Lists extends RecursiveAstVisitor<void> {
  final found = <ArgumentList>[];

  @override
  void visitArgumentList(ArgumentList node) {
    found.add(node);
    super.visitArgumentList(node);
  }
}
