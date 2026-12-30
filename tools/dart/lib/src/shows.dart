/// Reads the names of the `show` of an import or of an export.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'keys.dart';

/// The directives of [unit] that show one name, in groups that follow each
/// other in the file and differ only by this name.
List<List<NamespaceDirective>> showGroups(CompilationUnit unit) {
  final groups = <List<NamespaceDirective>>[];
  var source = '';
  for (final directive in unit.directives) {
    final shown = directive is NamespaceDirective ? shownNames(directive) : [];
    if (directive is! NamespaceDirective || shown.length != 1) {
      source = '';
      continue;
    }
    final own = _sourceWithoutShow(directive);
    if (own != source) groups.add([]);
    groups.last.add(directive);
    source = own;
  }
  return groups;
}

/// The names of the `show` of [directive]. Empty without a `show`, or when
/// [directive] also has another combinator.
List<SimpleIdentifier> shownNames(NamespaceDirective directive) {
  final combinators = directive.combinators;
  if (combinators.length != 1) return [];
  final combinator = combinators.first;
  if (combinator is! ShowCombinator) return [];
  return combinator.shownNames.toList();
}

/// [names] in alphabetical order.
List<SimpleIdentifier> sortedNames(List<SimpleIdentifier> names) {
  return stableSort(names, (name) => nameKey(name.name));
}

/// The text of [directive] up to its `show`, without its spaces.
String _sourceWithoutShow(NamespaceDirective directive) {
  final text = StringBuffer();
  var token = directive.firstTokenAfterCommentAndMetadata;
  while (token != directive.combinators.first.beginToken) {
    text.write('${token.lexeme} ');
    final next = token.next;
    if (next == null) break;
    token = next;
  }
  return text.toString();
}
