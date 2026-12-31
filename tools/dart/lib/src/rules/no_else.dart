/// Checks the rule prompts-export/apply-guidelines-generated/rules/no-else.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// No `else` after an `if` statement: the special case leaves first.
// hardening-rule: no-else
class NoElse extends AnalysisRule {
  NoElse()
    : super(
        description: 'No else after an if statement.',
        name: 'no_else',
      );

  static const code = LintCode(
    'no_else',
    'No else after an if statement.',
    correctionMessage: 'Try to leave early in the if branch, then write the main path.',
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
    registry.addIfStatement(this, _Visitor(this, context));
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
  void visitIfStatement(IfStatement node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    final keyword = node.elseKeyword;
    if (keyword == null) return;
    rule.reportAtToken(keyword);
  }
}

/// Whether [statement] ends with a jump: `return`, `throw`, `rethrow`,
/// `break` or `continue`.
bool leaves(Statement statement) {
  final last = statement is Block ? statement.statements.lastOrNull : statement;
  if (last is BreakStatement || last is ContinueStatement) return true;
  if (last is ReturnStatement) return true;
  if (last is! ExpressionStatement) return false;
  final expression = last.expression;
  return expression is RethrowExpression || expression is ThrowExpression;
}
