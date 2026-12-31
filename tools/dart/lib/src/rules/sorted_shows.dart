/// Checks the rule prompts-export/apply-guidelines-generated/rules/one-import.md of Hardening for
/// the order of the lines.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../shows.dart';

/// The imports of one library are in the alphabetical order of their names:
/// `directives_ordering` compares only the libraries.
// hardening-rule: one-import
class SortedShows extends AnalysisRule {
  SortedShows()
    : super(
        description: 'The imports of one library follow the order of names.',
        name: 'sorted_shows',
      );

  static const code = LintCode(
    'sorted_shows',
    "The import of '{0}' is not in alphabetical order.",
    correctionMessage: 'Try sorting the imports of this library by name.',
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
    for (final group in showGroups(node)) {
      final names = [for (final directive in group) ...shownNames(directive)];
      final sorted = sortedNames(names);
      for (var i = 0; i < names.length; i++) {
        if (names[i] == sorted[i]) continue;
        rule.reportAtNode(names[i], arguments: [names[i].name]);
        break;
      }
    }
  }
}
