/// Checks the rule prompts-export/apply-guidelines-generated/rules/no-forced-value.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// No `!` after a value or in a pattern: it hides that the value can be null,
/// and stops the code without a reason.
// hardening-rule: no-forced-value
class NoForcedValue extends AnalysisRule {
  NoForcedValue()
    : super(
        description: 'The code does not force a value that can be null.',
        name: 'no_forced_value',
      );

  static const code = LintCode(
    'no_forced_value',
    "This '!' forces a value that can be null.",
    correctionMessage: "Try an early return on null, a pattern, or '??'.",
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
      ..addNullAssertPattern(this, visitor)
      ..addPostfixExpression(this, visitor);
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
  void visitNullAssertPattern(NullAssertPattern node) {
    _report(node.operator);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    if (node.operator.type == TokenType.BANG) _report(node.operator);
  }

  void _report(Token token) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    rule.reportAtToken(token);
  }
}
