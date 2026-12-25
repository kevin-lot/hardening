// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/no_forced_value.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class NoForcedValueTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoForcedValue();
    super.setUp();
  }

  void test_cascade() async {
    await assertDiagnostics(
      r'''
void f(List<int>? a) {
  a!..clear();
}
''',
      [lint(26, 1)],
    );
  }

  void test_chain() async {
    await assertDiagnostics(
      r'''
int f(String? a) => a!.length;
''',
      [lint(21, 1)],
    );
  }

  void test_default_value() async {
    await assertNoDiagnostics(r'''
int f(int? a) => a ?? 0;
''');
  }

  void test_early_return() async {
    await assertNoDiagnostics(r'''
int f(int? a) {
  if (a == null) return 0;
  return a;
}
''');
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(path, 'int f(int? a) => a!;\n');
    await assertNoDiagnosticsInFile(path);
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
int f(int? a) => a!;
''');
  }

  void test_increment() async {
    await assertNoDiagnostics(r'''
void f(int a) {
  a++;
}
''');
  }

  void test_index() async {
    await assertDiagnostics(
      r'''
int f(Map<String, int> a) => a['b']!;
''',
      [lint(35, 1)],
    );
  }

  void test_negation() async {
    await assertNoDiagnostics(r'''
bool f(bool a, int b) => !a && b != 1;
''');
  }

  void test_null_check_pattern() async {
    await assertNoDiagnostics(r'''
void f(int? a) {
  if (a case final b?) print(b);
}
''');
  }

  void test_pattern() async {
    await assertDiagnostics(
      r'''
void f(int? a) {
  if (a case final b!) print(b);
}
''',
      [lint(37, 1)],
    );
  }

  void test_reason_of_a_bug() async {
    await assertNoDiagnostics(r'''
int f(int? a) => a ?? (throw ArgumentError('No a.'));
''');
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoForcedValueTest);
  });
}
