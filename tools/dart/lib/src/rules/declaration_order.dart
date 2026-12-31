/// Checks the rule prompts-export/apply-guidelines-generated/rules/order-dart.md of Hardening for
/// the kinds of declarations.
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
import 'sorted_functions.dart';

/// The order of a class body, for the messages.
const classOrder = 'constructors, fields, getters and setters, methods';

/// The order of a file, for the messages.
const fileOrder =
    'typedefs, extension types, variables, types with their extensions, '
    'other extensions, functions';

/// The order of the declarations of a file and of a class: rules/order-dart.md.
// hardening-rule: order-dart
class DeclarationOrder extends AnalysisRule {
  DeclarationOrder()
    : super(
        description:
            'The declarations of a file and of a class are in the order of '
            'rules/order-dart.md of Hardening.',
        name: 'declaration_order',
      );

  static const code = LintCode(
    'declaration_order',
    "The declaration '{0}' is not in its place: {1}.",
    correctionMessage: 'Try ordering the declarations.',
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
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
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

/// The group of [item] in [container]: the first parts of its key, before
/// the name. The fixes keep short items of one group together.
String declarationGroup(
  AstNode container,
  Declaration item,
) {
  final key = container is CompilationUnit ? _fileKey(item, const {}) : _memberKey(item);
  return key.take(2).join(' ');
}

/// A token that names [item]: its name, or its first token.
Token declarationName(Declaration item) {
  return switch (item) {
    ClassDeclaration(:final namePart) => namePart.typeName,
    ConstructorDeclaration(:final name?) => name,
    EnumDeclaration(:final namePart) => namePart.typeName,
    ExtensionDeclaration(:final name?) => name,
    ExtensionTypeDeclaration(:final namePart) => namePart.typeName,
    FieldDeclaration(:final fields) => fields.variables.first.name,
    FunctionDeclaration(:final name) => name,
    MethodDeclaration(:final name) => name,
    MixinDeclaration(:final name) => name,
    TopLevelVariableDeclaration(:final variables) => variables.variables.first.name,
    TypeAlias(:final name) => name,
    _ => item.firstTokenAfterCommentAndMetadata,
  };
}

/// The declarations of [container], in their order in the source.
List<Declaration> declarationsOf(AstNode container) {
  return switch (container) {
    ClassBody(:final members) || EnumBody(:final members) => [...members],
    CompilationUnit(:final declarations) => [...declarations],
    _ => [],
  };
}

/// The declarations of [container] in the order of rules/order-dart.md. The
/// methods and the functions keep their order: sorted_functions sorts them.
List<Declaration> orderedDeclarations(AstNode container) {
  final items = declarationsOf(container);
  if (container is! CompilationUnit) return stableSort(items, _memberKey);
  final types = {
    for (final item in items)
      if (_isType(item)) _plainName(item): item,
  };
  return stableSort(items, (item) => _fileKey(item, types));
}

/// The parts of a key for [extension]: its type, then its name. An extension
/// without a name comes first.
List<Object> _extensionKey(ExtensionDeclaration extension) {
  final name = extension.name?.lexeme;
  return [...nameKey(_typeOf(extension)), if (name == null) 0 else 1, ...nameKey(name ?? '')];
}

/// The parts of a key for [field]: `static const`, `static`, `late`, the
/// fields with an initializer in their order, then the others by name.
List<Object> _fieldKey(FieldDeclaration field) {
  final name = nameKey(field.fields.variables.first.name.lexeme);
  if (field.isStatic && field.fields.isConst) return [0, ...name];
  if (field.isStatic) return [1, ...name];
  if (field.fields.isLate) return [2, ...name];
  if (field.fields.variables.first.initializer != null) return [3];
  return [4, ...name];
}

/// The key of [item] in a file. An extension of a type of the file comes just
/// after that type.
List<Object> _fileKey(
  Declaration item,
  Map<String, Declaration> types,
) {
  final name = _plainName(item);
  if (item is TopLevelVariableDeclaration) {
    return [2, if (item.variables.isConst) 0 else 1, ...nameKey(name)];
  }
  if (item is FunctionTypeAlias || item is GenericTypeAlias) {
    return [0, ...nameKey(name)];
  }
  if (item is FunctionDeclaration) return [5];
  if (item is ExtensionDeclaration) {
    final owner = types[_typeOf(item).replaceFirst(RegExp(r'\?$'), '')];
    if (owner == null) return [4, ..._extensionKey(item)];
    return [_typePlace(owner), ..._typeKey(owner), 1, ..._extensionKey(item)];
  }
  return [_typePlace(item), ..._typeKey(item), 0];
}

bool _isType(Declaration item) {
  return item is ClassDeclaration ||
      item is ClassTypeAlias ||
      item is EnumDeclaration ||
      item is ExtensionTypeDeclaration ||
      item is MixinDeclaration;
}

/// The kind of [type], in the order of rules/order-dart.md.
int _kindRank(Declaration type) {
  return switch (type) {
    ClassDeclaration(sealedKeyword: _?) => 0,
    ClassDeclaration(interfaceKeyword: _?) => 1,
    ClassDeclaration(abstractKeyword: _?) => 2,
    ClassDeclaration(baseKeyword: _?) => 3,
    ClassDeclaration(mixinKeyword: _?) => 4,
    MixinDeclaration() => 5,
    EnumDeclaration() => 6,
    ClassDeclaration(finalKeyword: _?) => 7,
    _ => 8,
  };
}

/// The key of [member] in a class body: constructors, fields, getters and
/// setters, then the methods.
List<Object> _memberKey(Declaration member) {
  return switch (member) {
    ConstructorDeclaration(:final name) => [0, if (name == null) 0 else 1, ...nameKey(name?.lexeme ?? '')],
    FieldDeclaration() => [1, ..._fieldKey(member)],
    MethodDeclaration(isGetter: true) || MethodDeclaration(isSetter: true) => [
      2,
      groups.indexOf(groupOf(member)),
      ...nameKey(member.name.lexeme),
      if (member.isSetter) 1 else 0,
    ],
    _ => [3],
  };
}

String _plainName(Declaration item) {
  return switch (item) {
    ExtensionDeclaration(:final name) => name?.lexeme ?? '',
    _ => declarationName(item).lexeme,
  };
}

/// The parts of a key for a type: public before private, its kind, then its
/// name.
List<Object> _typeKey(Declaration type) {
  final name = nameKey(_plainName(type));
  return [name.first, _kindRank(type), ...name.skip(1)];
}

/// The text of the type that [extension] extends.
String _typeOf(ExtensionDeclaration extension) {
  return extension.onClause?.extendedType.toSource() ?? '';
}

/// The place of [type] in a file: an extension type names a value, as a typedef
/// names a function, so it is next to the typedefs.
int _typePlace(Declaration type) {
  return type is ExtensionTypeDeclaration ? 1 : 3;
}
