/// Checks the rule "Order" of ~/Documents/dev/CLAUDE.md for functions.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// The functions of a file, and the methods of a class: the public ones,
/// then the private ones, each group by name.
class SortedFunctions extends AnalysisRule {
  SortedFunctions()
    : super(
        description:
            'Functions and methods are public, then private, each by name.',
        name: 'sorted_functions',
      );

  static const code = LintCode(
    'sorted_functions',
    "The function '{0}' is not in order: public, then private, each by name.",
    correctionMessage: 'Try sorting the functions.',
  );

  @override
  LintCode get diagnosticCode => code;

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
List<AstNode> containers(CompilationUnit unit) => [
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

/// The functions of [container], in their order in the source. Getters,
/// setters and operators are not functions here.
List<Declaration> functionsOf(AstNode container) => switch (container) {
  ClassBody(:final members) || EnumBody(:final members) => [
    for (final member in members)
      if (member is MethodDeclaration &&
          !member.isGetter &&
          !member.isOperator &&
          !member.isSetter)
        member,
  ],
  CompilationUnit(:final declarations) => [
    for (final declaration in declarations)
      if (declaration is FunctionDeclaration &&
          !declaration.isGetter &&
          !declaration.isSetter)
        declaration,
  ],
  _ => [],
};

/// The name of a function or of a method.
Token nameOf(Declaration function) => switch (function) {
  FunctionDeclaration(:final name) => name,
  MethodDeclaration(:final name) => name,
  _ => function.beginToken,
};

/// [functions] sorted: the public ones, then the private ones (`_`), each
/// group by name. Functions with the same name keep their order.
List<Declaration> sortedFunctions(List<Declaration> functions) {
  String key(Declaration function) {
    final name = nameOf(function).lexeme;
    final group = name.startsWith('_') ? '1' : '0';
    return '$group${name.replaceFirst(RegExp('^_+'), '')}';
  }

  final indices = [for (var i = 0; i < functions.length; i++) i]
    ..sort((a, b) {
      final byName = key(functions[a]).compareTo(key(functions[b]));
      if (byName != 0) return byName;
      return a.compareTo(b);
    });
  return [for (final i in indices) functions[i]];
}
