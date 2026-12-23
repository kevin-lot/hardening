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
      ..addAssignmentExpression(this, visitor)
      ..addCascadeExpression(this, visitor)
      ..addExpressionFunctionBody(this, visitor)
      ..addExpressionStatement(this, visitor)
      ..addForStatement(this, visitor)
      ..addMethodInvocation(this, visitor)
      ..addRegularFormalParameter(this, visitor)
      ..addReturnStatement(this, visitor)
      ..addVariableDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final RuleContext context;
  final AnalysisRule rule;

  /// `onPressed: save` and `unawaited(save())`.
  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      _checkGiven(
        argument.argumentExpression,
        wanted: argument.correspondingParameter?.type,
      );
    }
  }

  /// `button.onPressed = save`.
  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _checkGiven(node.rightHandSide, wanted: node.writeType);
  }

  @override
  void visitCascadeExpression(CascadeExpression node) {
    node.cascadeSections.forEach(_checkDropped);
  }

  /// `() => save()` in the place of a function that gives nothing.
  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    final wanted = _returnType(node.parent);
    if (isVoid(wanted)) {
      _checkDropped(node.expression);
      return;
    }
    _checkGiven(node.expression, wanted: wanted);
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    _checkDropped(node.expression);
  }

  /// `for (…; …; save())`.
  @override
  void visitForStatement(ForStatement node) {
    final parts = node.forLoopParts;
    if (parts is ForParts) parts.updaters.forEach(_checkDropped);
  }

  /// `save().ignore()`.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name != 'ignore') return;
    if (isResult(node.realTarget?.staticType)) _report(node);
  }

  /// `save().then((_) {})`.
  @override
  void visitRegularFormalParameter(RegularFormalParameter node) {
    if (node.name?.lexeme != '_') return;
    if (isResult(node.declaredFragment?.element.type)) _report(node);
  }

  /// `return save()` in a function that gives a `Future<void>`.
  @override
  void visitReturnStatement(ReturnStatement node) {
    final value = node.expression;
    if (value == null) return;
    final function = node.thisOrAncestorOfType<FunctionBody>()?.parent;
    _checkGiven(value, wanted: _returnType(function));
  }

  /// `final _ = save()` and `void Function() f = save`.
  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final value = node.initializer;
    if (value == null) return;
    if (node.name.lexeme == '_' && isResult(value.staticType)) {
      _report(node);
      return;
    }
    _checkGiven(value, wanted: node.declaredFragment?.element.type);
  }

  void _checkDropped(Expression value) {
    if (value is AssignmentExpression) return;
    // The value of `await Future.wait(…)` is a list: read the type of the future.
    final source = value is AwaitExpression ? value.expression : value;
    if (isResult(source.staticType)) _report(value);
  }

  void _checkGiven(Expression value, {required DartType? wanted}) {
    if (dropsResult(type: value.staticType, wanted: wanted)) _report(value);
  }

  void _report(AstNode node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(content: unit.content, path: unit.file.path)) return;
    rule.reportAtNode(node);
  }
}

/// What [function] gives: a function, a closure or a method.
DartType? _returnType(AstNode? function) => switch (function) {
  FunctionExpression() => function.declaredFragment?.element.returnType,
  MethodDeclaration() => function.declaredFragment?.element.returnType,
  _ => null,
};
