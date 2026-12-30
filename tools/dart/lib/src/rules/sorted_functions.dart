/// Checks the rule prompts-export/apply-guidelines-generated/rules/order-dart.md of Hardening for
/// functions.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../keys.dart';

/// The groups of functions, in the order of rules/order-dart.md. `@override` is
/// public.
const groups = [
  'static',
  'static private',
  'abstract',
  'public',
  'operator',
  'protected',
  'private',
];

/// The order of the groups, for the messages.
const order =
    'static, static private, abstract, public, operators, @protected, private';

/// The functions of a file, and the methods of a class: in the order of
/// [groups], each group by name.
// hardening-rule: order-dart
class SortedFunctions extends AnalysisRule {
  SortedFunctions()
    : super(
        description:
            'Functions and methods are in the order of their groups, each by '
            'name.',
        name: 'sorted_functions',
      );

  static const code = LintCode(
    'sorted_functions',
    "The function '{0}' is not in order: $order, each by name.",
    correctionMessage: 'Try sorting the functions.',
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
    registry.addCompilationUnit(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(content: unit.content, path: unit.file.path)) return;
    for (final container in containers(node)) {
      final functions = functionsOf(container);
      final sorted = sortedFunctions(functions);
      for (var i = 0; i < functions.length; i++) {
        if (functions[i] == sorted[i]) continue;
        final name = nameOf(functions[i]);
        rule.reportAtToken(name, arguments: [name.lexeme]);
        break;
      }
    }
  }
}

/// The file and the body of each class, enum, extension and mixin.
List<AstNode> containers(CompilationUnit unit) {
  return [
    unit,
    for (final declaration in unit.declarations)
      ?switch (declaration) {
        ClassDeclaration(:final body) => body,
        EnumDeclaration(:final body) => body,
        ExtensionDeclaration(:final body) => body,
        ExtensionTypeDeclaration(:final body) => body,
        MixinDeclaration(:final body) => body,
        _ => null,
      },
  ];
}

/// The functions of [container], in their order in the source. In a class,
/// declaration_order puts the getters and the setters before the methods.
List<Declaration> functionsOf(AstNode container) {
  return switch (container) {
    ClassBody(:final members) || EnumBody(:final members) => [
      for (final member in members)
        if (member is MethodDeclaration && !member.isGetter && !member.isSetter)
          member,
    ],
    CompilationUnit(:final declarations) => [
      for (final declaration in declarations)
        if (declaration is FunctionDeclaration) declaration,
    ],
    _ => [],
  };
}

/// The group of [function], one of [groups].
String groupOf(Declaration function) {
  final private = nameOf(function).lexeme.startsWith('_');
  if (function is! MethodDeclaration) return private ? 'private' : 'public';
  if (function.isStatic) return private ? 'static private' : 'static';
  final noBody = function.body is EmptyFunctionBody;
  if (noBody && function.externalKeyword == null) return 'abstract';
  if (private) return 'private';
  if (function.isOperator) return 'operator';
  if (isProtected(function)) return 'protected';
  return 'public';
}

/// The name of a function or of a method.
Token nameOf(Declaration function) {
  return switch (function) {
    FunctionDeclaration(:final name) => name,
    MethodDeclaration(:final name) => name,
    _ => function.beginToken,
  };
}

/// [functions] sorted: in the order of [groups], each group by name.
/// Functions with the same name, as a getter and its setter, keep their order.
List<Declaration> sortedFunctions(List<Declaration> functions) {
  return stableSort(
    functions,
    (function) => [
      groups.indexOf(groupOf(function)),
      ...nameKey(nameOf(function).lexeme),
    ],
  );
}
