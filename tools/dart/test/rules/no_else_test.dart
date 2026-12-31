// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/fixes/drop_else.dart';
import 'package:hardening/src/rules/no_else.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class NoElseTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoElse();
    super.setUp();
  }

  void test_collection_if_keeps_its_else() async {
    await assertNoDiagnostics(r'''
List<int> f(bool a) => [if (a) 1 else 2];
''');
  }

  void test_conditional_expression() async {
    await assertNoDiagnostics(r'''
int f(bool a) => a ? 1 : 2;
''');
  }

  void test_else() async {
    await assertDiagnostics(
      r'''
void f(bool a) {
  if (a) {
    return;
  } else {
    f(a);
  }
}
''',
      [lint(44, 4)],
    );
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(
      path,
      'void f(bool a) {\n  if (a) return; else f(a);\n}\n',
    );
    await assertNoDiagnosticsInFile(path);
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f(bool a) {
  if (a) return; else f(a);
}
''');
  }

  void test_if_without_else() async {
    await assertNoDiagnostics(r'''
void f(bool a) {
  if (a) return;
  f(a);
}
''');
  }
}

class _Ifs extends RecursiveAstVisitor<void> {
  IfStatement? first;

  @override
  void visitIfStatement(IfStatement node) {
    first ??= node;
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoElseTest);
  });

  group(
    'the fix',
    () {
      test(
        'keeps an else after a branch that does not leave',
        () {
          expect(
            _fixed('void f(bool a) {\n  if (a) g(); else h();\n}\n'),
            isNull,
          );
        },
      );

      test(
        'keeps an else next to a comment',
        () {
          const source =
              'void f(bool a) {\n  if (a) {\n    return;\n  } // why\n'
              '  else {\n    h();\n  }\n}\n';
          expect(_fixed(source), isNull);
        },
      );

      test(
        'moves an else if after a branch that continues',
        () {
          expect(
            _fixed(
              'void f(List<int> xs) {\n  for (final x in xs) {\n'
              '    if (x > 0) continue; else if (x < 0) g(x);\n  }\n}\n',
            ),
            'void f(List<int> xs) {\n  for (final x in xs) {\n'
            '    if (x > 0) continue;\n    if (x < 0) g(x);\n  }\n}\n',
          );
        },
      );

      test(
        'moves the else block one level out',
        () {
          expect(
            _fixed(
              'void f(bool a) {\n  if (a) {\n    g();\n    return;\n  } else {\n'
              '    h();\n\n    i();\n  }\n}\n',
            ),
            'void f(bool a) {\n  if (a) {\n    g();\n    return;\n  }\n'
            '  h();\n\n  i();\n}\n',
          );
        },
      );

      test(
        'removes an else after a throw',
        () {
          expect(
            _fixed('void f(bool a) {\n  if (a) throw 1; else {\n    h();\n  }\n}\n'),
            'void f(bool a) {\n  if (a) throw 1;\n  h();\n}\n',
          );
        },
      );
    },
  );
}

/// [source] after the fix on its first `if` statement, or null.
String? _fixed(String source) {
  final unit = parseString(content: source).unit;
  final statement = (_Ifs()..visitCompilationUnit(unit)).first ?? fail('No if.');
  final edit = dropElseEdit(statement, source);
  if (edit == null) return null;
  return source.replaceRange(
    edit.range.offset,
    edit.range.end,
    edit.text,
  );
}
