/// Checks the rule prompts-export/apply-guidelines-generated/rules/order-dart.md of Hardening for
/// named arguments.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../keys.dart';

/// Flutter wants these last (`sort_child_properties_last`): a rule of the
/// language, in this order.
const _last = ['child', 'children'];

/// Named arguments in alphabetical order; `child` and `children` last. A value
/// that changes something goes out of the call first: no-effect-in-value.
// hardening-rule: order-dart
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
        "Try sorting the named arguments, with 'child' and 'children' last. "
        'First move a value that changes something to a variable.',
  );

  @override
  LintCode get diagnosticCode {
    return code;
  }

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addArgumentList(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitArgumentList(ArgumentList node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    final named = namedArguments(node);
    final sorted = sortedArguments(node);
    for (var i = 0; i < named.length; i++) {
      if (named[i] == sorted[i]) continue;
      final name = named[i].name;
      rule.reportAtOffset(
        name.offset,
        name.length,
        arguments: [name.lexeme],
      );
      return;
    }
  }
}

/// Alphabetical order without case, then the names of [_last] in their own
/// order.
int compareArgumentNames(
  String a,
  String b,
) {
  final lastA = _last.indexOf(a);
  final lastB = _last.indexOf(b);
  if (lastA == -1 && lastB == -1) return compareKeys(nameKey(a), nameKey(b));
  if (lastA == -1) return -1;
  if (lastB == -1) return 1;
  return lastA.compareTo(lastB);
}

/// Whether a fix can move the named arguments of [list]: no value runs code. A
/// tool cannot see that a method changes something, so a person moves these.
bool isSortable(ArgumentList list) {
  return namedArguments(list).every((argument) => runsNoCode(argument.argumentExpression));
}

/// The named arguments of [list], in their order in the source.
List<NamedArgument> namedArguments(ArgumentList list) {
  return list.arguments.whereType<NamedArgument>().toList();
}

/// Whether [expression] runs no code: a literal, a name, a function or a
/// constant.
bool runsNoCode(Expression expression) {
  if (expression.inConstantContext) return true;
  return switch (expression) {
    FunctionExpression() || Identifier() || Literal() || ThisExpression() => _literalRunsNoCode(expression),
    InstanceCreationExpression(:final isConst) => isConst,
    ParenthesizedExpression(:final expression) => runsNoCode(expression),
    PrefixExpression(:final operator, :final operand) => operator.lexeme == '-' && operand is Literal,
    PropertyAccess(:final target?) => runsNoCode(target),
    _ => false,
  };
}

/// The named arguments of [list], in the order of the rule.
List<NamedArgument> sortedArguments(ArgumentList list) {
  return namedArguments(list)..sort((a, b) => compareArgumentNames(a.name.lexeme, b.name.lexeme));
}

/// Whether the parts of a literal run no code: a string with values inside,
/// or a list, a set or a map.
bool _literalRunsNoCode(Expression literal) {
  return switch (literal) {
    ListLiteral(:final elements) ||
    SetOrMapLiteral(:final elements) => elements.every((element) => element is Expression && runsNoCode(element)),
    StringInterpolation(:final elements) => elements.every(
      (element) => element is! InterpolationExpression || runsNoCode(element.expression),
    ),
    _ => true,
  };
}
