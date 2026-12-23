// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/no_positional_record_getter.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoPositionalRecordGetterTest);
  });
}

@reflectiveTest
class NoPositionalRecordGetterTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoPositionalRecordGetter();
    super.setUp();
  }

  void test_call_result() async {
    await assertDiagnostics(
      r'''
(int, int) f() => (1, 2);

final x = f().$2;
''',
      [lint(41, 2)],
    );
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(path, 'int f((int, int) x) => x.\$1;\n');
    await assertNoDiagnosticsInFile(path);
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
int f((int, int) x) => x.$1;
''');
  }

  void test_getter_of_a_class() async {
    await assertNoDiagnostics(r'''
class C {
  int get $1 => 1;
}

int f(C c) => c.$1;
''');
  }

  void test_getter_of_a_getter() async {
    await assertDiagnostics(
      r'''
int f((String, int) x) => x.$1.length;
''',
      [lint(28, 2)],
    );
  }

  void test_in_an_extension_type() async {
    await assertDiagnostics(
      r'''
extension type A((int, int) _value) {
  int get first => _value.$1;
}
''',
      [lint(64, 2)],
    );
  }

  void test_named_field() async {
    await assertNoDiagnostics(r'''
int f(({int a}) x) => x.a;
''');
  }

  void test_null_aware() async {
    await assertDiagnostics(
      r'''
int? f((int, int)? x) => x?.$1;
''',
      [lint(28, 2)],
    );
  }

  void test_pattern() async {
    await assertNoDiagnostics(r'''
int f((int, int) x) {
  final (a, b) = x;
  return a + b;
}
''');
  }

  void test_type_parameter() async {
    await assertDiagnostics(
      r'''
int f<T extends (int, int)>(T x) => x.$1;
''',
      [lint(38, 2)],
    );
  }

  void test_variable() async {
    await assertDiagnostics(
      r'''
int f((int, int) x) => x.$1;
''',
      [lint(25, 2)],
    );
  }
}
