/// Checks the rule rules/order.md of Hardening for the kinds of declarations.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import 'sorted_functions.dart';

/// The order of a class body, for the messages.
const classOrder = 'constructors, fields, methods';

/// The order of a file, for the messages.
const fileOrder =
    'public types, then private types, by name; extensions at the end';

/// In a class: the constructors, the fields, then the methods. In a file: the
/// types sorted by name, and the extensions at the end, sorted by name.
class DeclarationOrder extends AnalysisRule {
  DeclarationOrder()
    : super(
        description:
            'Constructors, fields, then methods. Types by name, extensions '
            'at the end.',
        name: 'declaration_order',
      );

  static const code = LintCode(
    'declaration_order',
    "The declaration '{0}' is not in its place: {1}.",
    correctionMessage: 'Try ordering the declarations.',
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
      final items = declarationsOf(container);
      final ordered = orderedDeclarations(container);
      for (var i = 0; i < items.length; i++) {
        if (items[i] == ordered[i]) continue;
        final order = container is CompilationUnit ? fileOrder : classOrder;
        final token = declarationName(items[i]);
        rule.reportAtToken(token, arguments: [token.lexeme, order]);
        break;
      }
    }
  }
}

/// A token that names [item]: its name, or its first token.
Token declarationName(Declaration item) => switch (item) {
  ClassDeclaration(:final namePart) => namePart.typeName,
  ConstructorDeclaration(:final name?) => name,
  EnumDeclaration(:final namePart) => namePart.typeName,
  ExtensionDeclaration(:final name?) => name,
  ExtensionTypeDeclaration(:final namePart) => namePart.typeName,
  FieldDeclaration(:final fields) => fields.variables.first.name,
  FunctionDeclaration(:final name) => name,
  MethodDeclaration(:final name) => name,
  MixinDeclaration(:final name) => name,
  TopLevelVariableDeclaration(:final variables) =>
    variables.variables.first.name,
  TypeAlias(:final name) => name,
  _ => item.firstTokenAfterCommentAndMetadata,
};

/// The declarations of [container], in their order in the source.
List<Declaration> declarationsOf(AstNode container) => switch (container) {
  ClassBody(:final members) || EnumBody(:final members) => [...members],
  CompilationUnit(:final declarations) => [...declarations],
  _ => [],
};

/// The declarations of [container] in their order. A class keeps the order
/// inside each kind: sorted_functions sorts the methods.
List<Declaration> orderedDeclarations(AstNode container) {
  final items = declarationsOf(container);
  if (container is! CompilationUnit) {
    int rank(Declaration item) => switch (item) {
      ConstructorDeclaration() => 0,
      FieldDeclaration() => 1,
      _ => 2,
    };
    return _stableSort(items, (a, b) => rank(a).compareTo(rank(b)));
  }
  final others = [
    for (final item in items)
      if (item is! ExtensionDeclaration) item,
  ];
  final types = _stableSort([
    for (final item in others)
      if (_isType(item)) item,
  ], (a, b) => _name(a).compareTo(_name(b)));
  var next = 0;
  final extensions = _stableSort([
    for (final item in items)
      if (item is ExtensionDeclaration) item,
  ], (a, b) => _name(a).compareTo(_name(b)));
  return [
    for (final item in others) _isType(item) ? types[next++] : item,
    ...extensions,
  ];
}

bool _isType(Declaration item) =>
    item is ClassDeclaration ||
    item is ClassTypeAlias ||
    item is EnumDeclaration ||
    item is ExtensionTypeDeclaration ||
    item is MixinDeclaration;

/// The key that sorts [item]: public names first, then the names with `_`.
String _name(Declaration item) {
  final name = _plainName(item);
  if (!name.startsWith('_')) return '0$name';
  return '1${name.replaceFirst(RegExp('^_+'), '')}';
}

String _plainName(Declaration item) => switch (item) {
  ExtensionDeclaration(:final name, :final onClause) =>
    name?.lexeme ?? onClause?.extendedType.toSource() ?? '',
  _ => declarationName(item).lexeme,
};

/// [items] sorted by [compare]; equal items keep their order.
List<Declaration> _stableSort(
  List<Declaration> items,
  int Function(Declaration, Declaration) compare,
) {
  final indices = [for (var i = 0; i < items.length; i++) i]
    ..sort((a, b) {
      final order = compare(items[a], items[b]);
      if (order != 0) return order;
      return a.compareTo(b);
    });
  return [for (final i in indices) items[i]];
}
