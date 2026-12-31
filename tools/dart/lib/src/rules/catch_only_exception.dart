/// Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md of Hardening for
/// the values that the code catches.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../error_type.dart';
import '../generated.dart';

/// A `catch` names the exception of a library: a general type hides the bugs
/// and the failures that nobody expects.
// hardening-rule: typed-errors
class CatchOnlyException extends AnalysisRule {
  CatchOnlyException()
    : super(
        description: 'A catch names the exception of a library.',
        name: 'catch_only_exception',
      );

  static const code = LintCode(
    'catch_only_exception',
    'This catch is too general, or it catches a bug: it hides an error.',
    correctionMessage: 'Try the exact exception that the library throws.',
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
      ..addCatchClause(this, visitor)
      ..addMethodInvocation(this, visitor);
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
  void visitCatchClause(CatchClause node) {
    final type = node.exceptionType;
    if (type == null) {
      _report(node.beginToken);
      return;
    }
    if (_isGeneral(type.type) || isError(type.type)) _report(type.beginToken);
  }

  /// The forms of a future and of a stream that catch all the types:
  /// `catchError`, `handleError`, `onError<Object>` and `then(onError: …)`.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    final type = node.realTarget?.staticType;
    if (type is! InterfaceType) return;
    if (!type.isDartAsyncFuture && !type.isDartAsyncStream) return;
    final isGeneral = switch (node.methodName.name) {
      'catchError' || 'handleError' => !_hasArgument(node, 'test'),
      'onError' => _isGeneral(node.typeArgumentTypes?.firstOrNull),
      'then' => _hasArgument(node, 'onError'),
      _ => false,
    };
    if (isGeneral) _report(node.methodName.token);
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

/// Whether [call] has an argument with this [name].
bool _hasArgument(
  MethodInvocation call,
  String name,
) {
  return call.argumentList.arguments.whereType<NamedArgument>().any((argument) => argument.name.lexeme == name);
}

/// Whether [type] is `Object` or `Exception`.
bool _isGeneral(DartType? type) {
  if (type is! InterfaceType) return false;
  return type.isDartCoreObject || type.element.name == 'Exception' && type.element.library.isDartCore;
}
