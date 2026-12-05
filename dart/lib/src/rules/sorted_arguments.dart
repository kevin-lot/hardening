/// Checks the rule "Order" of ~/Documents/dev/CLAUDE.md for named arguments.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// Flutter wants these last (`sort_child_properties_last`): a rule of the
/// language, in this order.
const _last = ['child', 'children'];

/// Named arguments in alphabetical order; `child` and `children` last.
class SortedArguments extends AnalysisRule {
  SortedArguments()
    : super(
        description:
            'Named arguments are in alphabetical order, with child and '
            'children last.',
        name: 'sorted_arguments',
      );

  static const code = LintCode(
    'sorted_arguments',
    "The named argument '{0}' is not in alphabetical order.",
    correctionMessage:
        "Try sorting the named arguments, with 'child' and 'children' last.",
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addArgumentList(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitArgumentList(ArgumentList node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(content: unit.content, path: unit.file.path)) return;
    final named = namedArguments(node);
    final sorted = sortedArguments(node);
    for (var i = 0; i < named.length; i++) {
      if (named[i] == sorted[i]) continue;
      final name = named[i].name;
      rule.reportAtOffset(name.offset, name.length, arguments: [name.lexeme]);
      return;
    }
  }
}

/// Alphabetical order, then the names of [_last] in their own order.
int compareArgumentNames(String a, String b) {
  final lastA = _last.indexOf(a);
  final lastB = _last.indexOf(b);
  if (lastA == -1 && lastB == -1) return a.compareTo(b);
  if (lastA == -1) return -1;
  if (lastB == -1) return 1;
  return lastA.compareTo(lastB);
}

/// The named arguments of [list], in their order in the source.
List<NamedArgument> namedArguments(ArgumentList list) =>
    list.arguments.whereType<NamedArgument>().toList();

/// The named arguments of [list], in the order of the rule.
List<NamedArgument> sortedArguments(ArgumentList list) =>
    namedArguments(list)
      ..sort((a, b) => compareArgumentNames(a.name.lexeme, b.name.lexeme));
