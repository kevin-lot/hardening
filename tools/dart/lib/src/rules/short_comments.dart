/// Checks the rule prompts-export/apply-guidelines-generated/rules/short-comments.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/source/line_info.dart';

import '../generated.dart';

/// The most lines a comment can have.
const maxCommentLines = 2;

/// Directives for the tools, not text for the reader: they do not count.
final _directive = RegExp(
  r'^//\s*(coverage:|dart format|hardening-rule:|ignore:|ignore_for_file:)',
);

/// A comment has 1 or 2 lines. Code blocks of doc comments do not count.
// hardening-rule: short-comments
class ShortComments extends AnalysisRule {
  ShortComments()
    : super(
        description: 'A comment has $maxCommentLines lines at most.',
        name: 'short_comments',
      );

  static const code = LintCode(
    'short_comments',
    'This comment has {0} lines; the most is $maxCommentLines.',
    correctionMessage: 'Try a shorter comment that tells why.',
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
    for (final block in commentBlocks(node.beginToken, node.lineInfo)) {
      final lines = countedLines(block, node.lineInfo);
      if (lines <= maxCommentLines) continue;
      final first = block.first;
      rule.reportAtOffset(
        first.offset,
        block.last.end - first.offset,
        arguments: [lines],
      );
    }
  }
}

/// The comments of the file, in blocks: `//` lines that follow each other,
/// of the same kind (doc or not). A `/* */` comment is a block of its own.
List<List<Token>> commentBlocks(Token first, LineInfo lineInfo) {
  final blocks = <List<Token>>[];
  int line(int offset) {
    return lineInfo.getLocation(offset).lineNumber;
  }

  Token? token = first;
  while (token != null) {
    Token? comment = token.precedingComments;
    while (comment != null) {
      final previous = blocks.isEmpty ? null : blocks.last.last;
      final joins =
          previous != null &&
          _isLine(previous) &&
          _isLine(comment) &&
          _isDoc(previous) == _isDoc(comment) &&
          line(comment.offset) == line(previous.offset) + 1;
      if (joins) {
        blocks.last.add(comment);
        comment = comment.next;
        continue;
      }
      blocks.add([comment]);
      comment = comment.next;
    }
    if (token.isEof) break;
    token = token.next;
  }
  return blocks;
}

/// The lines of [block] a reader reads: no directive, no code block.
int countedLines(List<Token> block, LineInfo lineInfo) {
  final text = [for (final comment in block) ...comment.lexeme.split('\n')]
      .map((line) => line.trim());
  var count = 0;
  var inCode = false;
  for (final line in text) {
    final body = line.replaceFirst(RegExp(r'^(///?|/\*+|\*/?)\s?'), '');
    if (body.startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (inCode || _directive.hasMatch(line)) continue;
    // The ends of a /* */ comment alone on their line.
    if (body.isEmpty && (line.startsWith('/*') || line.endsWith('*/'))) {
      continue;
    }
    count++;
  }
  return count;
}

bool _isDoc(Token comment) {
  return comment.lexeme.startsWith('///');
}

bool _isLine(Token comment) {
  return comment.lexeme.startsWith('//');
}
