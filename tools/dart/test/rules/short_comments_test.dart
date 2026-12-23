// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/short_comments.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class ShortCommentsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = ShortComments();
    super.setUp();
  }

  void test_block_comment_of_three_lines() async {
    await assertDiagnostics(
      r'''
/* One.
   Two.
   Three. */
void f() {}
''',
      [lint(0, 28)],
    );
  }

  void test_code_block_does_not_count() async {
    await assertNoDiagnostics(r'''
/// Adds one:
/// ```dart
/// final two = f(1);
/// ```
int f(int x) => x + 1;
''');
  }

  void test_directives_do_not_count() async {
    await assertNoDiagnostics(r'''
// One.
// Two.
// ignore: unused_element
void _f() {}
''');
  }

  void test_doc_and_line_comments_are_apart() async {
    await assertNoDiagnostics(r'''
// One.
// Two.
/// Three.
void f() {}
''');
  }

  void test_doc_comment_of_three_lines() async {
    await assertDiagnostics(
      r'''
/// One.
/// Two.
/// Three.
void f() {}
''',
      [lint(0, 28)],
    );
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(path, '/// One.\n/// Two.\n/// Three.\nvoid f() {}\n');
    await assertNoDiagnosticsInFile(path);
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
/// One.
/// Two.
/// Three.
void f() {}
''');
  }

  void test_marker_of_the_tool_index_does_not_count() async {
    await assertNoDiagnostics(r'''
// One.
// Two.
// hardening-rule: no-else
void f() {}
''');
  }

  void test_two_lines() async {
    await assertNoDiagnostics(r'''
/// One.
/// Two.
void f() {
  // One.
  // Two.
  f();
  // Three, apart.
}
''');
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ShortCommentsTest);
  });
}
