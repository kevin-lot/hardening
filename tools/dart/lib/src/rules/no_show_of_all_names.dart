/// Checks the rule prompts-export/apply-guidelines-generated/rules/one-import.md of Hardening for
/// the imports of all the names.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../shows.dart';

/// No `show` when the file imports all the names of the library.
// hardening-rule: one-import
class NoShowOfAllNames extends AnalysisRule {
  NoShowOfAllNames()
    : super(
        description: 'No show when the imports take all the names.',
        name: 'no_show_of_all_names',
      );

  static const code = LintCode(
    'no_show_of_all_names',
    'The imports of this library show all its names.',
    correctionMessage: 'Try one import without show.',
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
    for (final group in showGroups(node)) {
      final first = group.first;
      if (first is! ImportDirective) continue;
      // A condition can give another library, with other names.
      if (first.configurations.isNotEmpty) continue;
      final library = first.libraryImport?.importedLibrary;
      if (library == null) continue;
      final shown = {
        for (final directive in group)
          for (final name in shownNames(directive)) name.name,
      };
      if (!shown.containsAll(_names(library))) continue;
      rule.reportAtNode(first.uri);
    }
  }
}

/// The names that an import of [library] can show. A setter has the name of
/// its getter.
Set<String> _names(LibraryElement library) => {
  for (final name in library.exportNamespace.definedNames2.keys)
    name.replaceFirst(RegExp(r'(?<=\w)=$'), ''),
};
