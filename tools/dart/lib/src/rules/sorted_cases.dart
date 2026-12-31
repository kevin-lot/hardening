/// Checks the rule prompts-export/apply-guidelines-generated/rules/order.md of Hardening for the
/// cases of a `switch`.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../keys.dart';

/// The constant cases of a `switch` are in order: numbers by value, then names
/// and texts. Cases that can overlap keep their order.
// hardening-rule: order
class SortedCases extends AnalysisRule {
  SortedCases()
    : super(
        description: 'The constant cases of a switch are in order.',
        name: 'sorted_cases',
      );

  static const code = LintCode(
    'sorted_cases',
    "The case '{0}' is not in order.",
    correctionMessage: 'Try sorting the cases, with the default case last.',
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
    final visitor = _Visitor(this, context);
    registry
      ..addSwitchExpression(this, visitor)
      ..addSwitchStatement(this, visitor);
  }
}

/// A case of a `switch`, with all the patterns that run the same code.
class _Case {
  _Case({
    required this.isCatchAll,
    required this.patterns,
  });

  /// Whether the case takes each value: `default` or `_`.
  final bool isCatchAll;

  /// The patterns, or null for one with a guard or a label.
  final List<DartPattern>? patterns;
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitSwitchExpression(SwitchExpression node) {
    _check([
      for (final member in node.cases) _caseOf([member.guardedPattern]),
    ]);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    if (node.members.any((member) => member.labels.isNotEmpty)) return;
    final cases = <_Case>[];
    var group = <SwitchMember>[];
    for (final member in node.members) {
      group.add(member);
      // An empty case runs the code of the next one.
      if (member.statements.isEmpty && member != node.members.last) continue;
      cases.add(_caseOfMembers(group));
      group = [];
    }
    _check(cases);
  }

  void _check(List<_Case> cases) {
    final sorted = [...cases];
    if (sorted.isNotEmpty && sorted.last.isCatchAll) sorted.removeLast();
    List<Object>? previous;
    DartPattern? wrong;
    for (final item in sorted) {
      final keys = _keysOf(item);
      if (keys == null) return;
      if (previous != null && compareKeys(previous, keys.first) > 0) {
        wrong ??= item.patterns?.first;
      }
      previous = keys.first;
    }
    if (wrong == null) return;
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    rule.reportAtNode(wrong, arguments: [wrong.toSource()]);
  }
}

/// The key of a constant: a number by its value, before a name or a text. Null
/// for another expression.
List<Object>? constantKey(Expression expression) {
  return switch (expression) {
    BooleanLiteral() ||
    DotShorthandPropertyAccess() ||
    Identifier() ||
    NullLiteral() ||
    PropertyAccess() => [1, ...nameKey(expression.toSource())],
    IntegerLiteral(:final value?) => [0, value],
    PrefixExpression(operand: IntegerLiteral(:final value?), :final operator) when operator.lexeme == '-' => [
      0,
      -value,
    ],
    SimpleStringLiteral(:final value) => [1, ...nameKey(value)],
    _ => null,
  };
}

/// The patterns on the sides of each `||`.
List<DartPattern> _alternatives(DartPattern pattern) {
  return switch (pattern) {
    LogicalOrPattern(:final leftOperand, :final rightOperand) => [
      ..._alternatives(leftOperand),
      ..._alternatives(rightOperand),
    ],
    _ => [pattern],
  };
}

_Case _caseOf(List<GuardedPattern> guarded) {
  final patterns = [for (final item in guarded) ..._alternatives(item.pattern)];
  return _Case(
    isCatchAll: guarded.any((item) => item.whenClause == null && item.pattern is WildcardPattern),
    patterns: guarded.any((item) => item.whenClause != null) ? null : patterns,
  );
}

_Case _caseOfMembers(List<SwitchMember> members) {
  if (members.any((member) => member is SwitchDefault)) {
    return _Case(isCatchAll: true, patterns: null);
  }
  return _caseOf([
    for (final member in members)
      if (member is SwitchPatternCase) member.guardedPattern,
  ]);
}

/// The keys of the patterns of [item], or null when one can overlap another
/// case.
List<List<Object>>? _keysOf(_Case item) {
  final keys = <List<Object>>[];
  for (final pattern in item.patterns ?? const <DartPattern>[]) {
    if (pattern is! ConstantPattern) return null;
    final key = constantKey(pattern.expression);
    if (key == null) return null;
    keys.add(key);
  }
  if (keys.isEmpty) return null;
  return keys;
}
