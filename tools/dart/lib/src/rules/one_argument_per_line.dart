/// Checks the rule prompts-export/apply-guidelines-generated/rules/one-argument-per-line.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// The most characters of the arguments that stay on one line.
const maxArguments = 40;

const _closers = {')', ']', '}'};

/// The comma after the last argument gives the lines: `dart format` keeps it, and puts each argument on its own line.
// hardening-rule: one-argument-per-line
class OneArgumentPerLine extends AnalysisRule {
  OneArgumentPerLine()
    : super(
        description: 'A long list has one argument on each line.',
        name: 'one_argument_per_line',
      );

  static const code = LintCode(
    'one_argument_per_line',
    'This list needs one item on each line.',
    correctionMessage: 'Try to put a comma after the last item, then format the code.',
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
      ..addArgumentList(this, visitor)
      ..addFormalParameterList(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final OneArgumentPerLine rule;

  @override
  void visitArgumentList(ArgumentList node) {
    _check(node);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    _check(node);
  }

  void _check(AstNode node) {
    final unit = context.currentUnit;
    if (unit == null ||
        isGenerated(
          content: unit.content,
          path: unit.file.path,
        )) {
      return;
    }
    final last = lastItem(node);
    if (last == null || !needsLines(node) || hasLastComma(last)) return;
    rule.reportAtToken(node.beginToken);
  }
}

/// Whether a comma follows [last], the last item of a list.
bool hasLastComma(AstNode last) {
  return last.endToken.next?.type == TokenType.COMMA;
}

/// The last argument or the last parameter of [list]. Null when the rule does not apply to it.
AstNode? lastItem(AstNode list) {
  if (list.thisOrAncestorOfType<InterpolationExpression>() != null) return null;
  return switch (list) {
    ArgumentList(:final arguments, :final parent) when parent is! Annotation => arguments.lastOrNull,
    FormalParameterList(:final parameters) when _hasName(list) => parameters.lastOrNull,
    _ => null,
  };
}

/// The length of the code between the parentheses of [list], on one line and without its comments.
int listLength(AstNode list) {
  var length = 0;
  var previous = list.beginToken;
  for (var token = previous.next; token != null && token.offset < list.end; token = token.next) {
    if (token.type == TokenType.COMMA && _closers.contains(token.next?.lexeme)) continue;
    final isOutside = token == list.endToken;
    if (!isOutside && _hasSpace(left: previous, right: token)) length++;
    if (!isOutside) length += token.length;
    previous = token;
  }
  return length;
}

/// Whether each item of [list] has its own line.
bool needsLines(AstNode list) {
  if (lastItem(list) == null) return false;
  if (list is FormalParameterList) return list.parameters.length > 1;
  if (list is! ArgumentList) return false;
  final hasLongInner = _innerArguments(list) != null && _isLong(list);
  if (list.arguments.length > 1 && _isLong(list)) return true;
  final outer = _outerArguments(list);
  return outer != null && _isLong(outer) && !hasLongInner;
}

/// The call of [argument]: `b(c)`, `A.b(c)` after the name of a class, or `p.A(c)`. A chain is not one. Without the
/// types of the code, the analyzer gives `p.A(c)`, the class of an import with a prefix, as the call of a method.
ArgumentList? _calledArguments(AstNode argument) {
  final value = argument is NamedArgument ? argument.argumentExpression : argument;
  return switch (value) {
    InstanceCreationExpression(:final argumentList) => argumentList,
    MethodInvocation(:final argumentList, :final methodName, :final target)
        when target == null || _isClass(target) || _isClass(methodName) =>
      argumentList,
    _ => null,
  };
}

/// Whether the function of [parameters] has a name: the parameters of a callback and of a type stay on one line.
bool _hasName(FormalParameterList parameters) {
  final parent = parameters.parent;
  if (parent is FunctionExpression) return parent.parent is FunctionDeclaration;
  return parent is ConstructorDeclaration || parent is MethodDeclaration;
}

/// Whether `dart format` writes a space between [left] and [right] on one line.
bool _hasSpace({
  required Token left,
  required Token right,
}) {
  const openers = {'(', '[', '{'};
  const dots = {'.', '..', '?.', '?..'};
  if (left.end == right.offset || openers.contains(left.lexeme)) return false;
  return !_closers.contains(right.lexeme) && !dots.contains(right.lexeme);
}

/// The arguments of the only argument of [list], when it is a call that has some.
ArgumentList? _innerArguments(ArgumentList list) {
  final argument = list.arguments.length == 1 ? list.arguments.first : null;
  if (argument == null) return null;
  final inner = _calledArguments(argument);
  return inner == null || inner.arguments.isEmpty ? null : inner;
}

bool _isClass(Expression target) {
  final name = switch (target) {
    PrefixedIdentifier(:final identifier) => identifier.name,
    SimpleIdentifier(:final name) => name,
    _ => '',
  };
  return name.startsWith(RegExp('_*[A-Z]'));
}

bool _isLong(ArgumentList list) {
  return listLength(list) > maxArguments;
}

/// The arguments of the call whose only argument is the call of [list].
ArgumentList? _outerArguments(ArgumentList list) {
  final argument = list.parent?.parent;
  final outer = argument is NamedArgument ? argument.parent : argument;
  return outer is ArgumentList && outer.parent is! Annotation && _innerArguments(outer) == list ? outer : null;
}
