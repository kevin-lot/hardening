// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/typedef_only_for_function.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class TypedefOnlyForFunctionTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = TypedefOnlyForFunction();
    super.setUp();
  }

  void test_class_type() async {
    await assertDiagnostics(
      r'''
typedef A = Uri;
''',
      [lint(8, 1)],
    );
  }

  void test_collection() async {
    await assertDiagnostics(
      r'''
typedef Json = Map<String, dynamic>;
''',
      [lint(8, 4)],
    );
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(path, 'typedef A = int;\n');
    await assertNoDiagnosticsInFile(path);
  }

  void test_function() async {
    await assertNoDiagnostics(r'''
typedef F = void Function(int a);
''');
  }

  void test_function_with_type_parameters() async {
    await assertNoDiagnostics(r'''
typedef F<T> = T Function(T a);
''');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
typedef A = int;
''');
  }

  void test_name_of_a_function_typedef() async {
    await assertDiagnostics(
      r'''
typedef F = void Function();
typedef G = F;
''',
      [lint(37, 1)],
    );
  }

  void test_nullable_function() async {
    await assertNoDiagnostics(r'''
typedef F = void Function()?;
''');
  }

  void test_old_form() async {
    await assertNoDiagnostics(r'''
typedef void F(int a);
''');
  }

  void test_record() async {
    await assertDiagnostics(
      r'''
typedef Cover = ({Uri url, int revision});
''',
      [lint(8, 5)],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(TypedefOnlyForFunctionTest);
  });
}
