/// Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md of Hardening for
/// the results that nobody reads.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../result.dart';

/// No `Result` that nobody reads: its failure would be lost.
// hardening-rule: typed-errors
class NoIgnoredResult extends AnalysisRule {
  NoIgnoredResult()
    : super(
        description: 'No Result that nobody reads.',
        name: 'no_ignored_result',
      );

  static const code = LintCode(
    'no_ignored_result',
    'Nobody reads this Result: its failure is lost.',
    correctionMessage: 'Try a switch on the result, or return it.',
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry
      ..addArgumentList(this, visitor)
      ..addCascadeExpression(this, visitor)
      ..addExpressionFunctionBody(this, visitor)
      ..addExpressionStatement(this, visitor)
      ..addMethodInvocation(this, visitor)
      ..addVariableDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final RuleContext context;
  final AnalysisRule rule;

  /// A function that gives a result, in the place of one that gives nothing:
  /// `onPressed: save`.
  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      final wanted = argument.correspondingParameter?.type;
      final value = argument.argumentExpression;
      final given = value.staticType;
      if (value is FunctionExpression) continue;
      if (wanted is! FunctionType || given is! FunctionType) continue;
      if (isVoid(wanted.returnType) && isResult(given.returnType)) {
        _report(value);
      }
    }
  }

  @override
  void visitCascadeExpression(CascadeExpression node) {
    node.cascadeSections.forEach(_checkDropped);
  }

  /// `() => save()` in the place of a function that gives nothing.
  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    final function = node.parent;
    final type = switch (function) {
      FunctionExpression() => function.declaredFragment?.element.returnType,
      MethodDeclaration() => function.declaredFragment?.element.returnType,
      _ => null,
    };
    if (isVoid(type)) _checkDropped(node.expression);
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    _checkDropped(node.expression);
  }

  /// `unawaited(save())` and `save().ignore()`.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    final future = switch (node.methodName.name) {
      'ignore' => node.realTarget,
      'unawaited' =>
        node.argumentList.arguments.firstOrNull?.argumentExpression,
      _ => null,
    };
    if (isResult(future?.staticType)) _report(node);
  }

  /// `final _ = save()`.
  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.name.lexeme != '_') return;
    if (isResult(node.initializer?.staticType)) _report(node);
  }

  void _checkDropped(Expression value) {
    if (value is AssignmentExpression) return;
    if (isResult(value.staticType)) _report(value);
  }

  void _report(AstNode node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(content: unit.content, path: unit.file.path)) return;
    rule.reportAtNode(node);
  }
}
