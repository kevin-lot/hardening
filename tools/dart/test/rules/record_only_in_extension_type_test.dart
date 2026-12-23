// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/record_only_in_extension_type.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(RecordOnlyInExtensionTypeTest);
  });
}

@reflectiveTest
class RecordOnlyInExtensionTypeTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RecordOnlyInExtensionType();
    super.setUp();
  }

  void test_extension_type() async {
    await assertNoDiagnostics(r'''
extension type A._(({int a, int b}) _value) {
  A({required int a, required int b}) : this._((a: a, b: b));
}
''');
  }

  void test_extension_type_with_a_nullable_record() async {
    await assertNoDiagnostics(r'''
extension type A(({int a})? value) {}
''');
  }

  void test_extension_type_with_type_parameters() async {
    await assertNoDiagnostics(r'''
extension type A<T>(({T a}) value) {}
''');
  }

  void test_field() async {
    await assertDiagnostics(
      r'''
class C {
  C(this.x);

  final ({int a, int b}) x;
}
''',
      [lint(32, 16)],
    );
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(path, 'void f((int, int) x) {}\n');
    await assertNoDiagnosticsInFile(path);
  }

  void test_function_type_in_a_representation() async {
    await assertDiagnostics(
      r'''
extension type A(void Function((int, int)) value) {}
''',
      [lint(31, 10)],
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f((int, int) x) {}
''');
  }

  void test_member_of_an_extension_type() async {
    await assertDiagnostics(
      r'''
extension type A(int value) {
  (int, int) get twice => (value, value);
}
''',
      [lint(32, 10)],
    );
  }

  void test_parameter() async {
    await assertDiagnostics(
      r'''
void f(({int a, int b}) x) {}
''',
      [lint(7, 16)],
    );
  }

  void test_primary_constructor_of_a_class() async {
    await assertDiagnostics(
      r'''
class C(final (int, int) x);
''',
      [lint(14, 10)],
    );
  }

  void test_private_return_type() async {
    await assertDiagnostics(
      r'''
// ignore: unused_element
(int, int)? _f() => null;
''',
      [lint(26, 11)],
    );
  }

  void test_record_in_the_record_of_an_extension_type() async {
    await assertDiagnostics(
      r'''
extension type A(({(int, int) a}) value) {}
''',
      [lint(19, 10)],
    );
  }

  void test_switch_on_a_record_literal() async {
    await assertNoDiagnostics(r'''
int f(bool a, bool b) => switch ((a, b)) {
  (true, true) => 1,
  _ => 0,
};
''');
  }

  void test_type_argument() async {
    await assertDiagnostics(
      r'''
final xs = <(int, int)>[];
''',
      [lint(12, 10)],
    );
  }

  void test_type_argument_in_a_representation() async {
    await assertDiagnostics(
      r'''
extension type A(List<(int, int)> value) {}
''',
      [lint(22, 10)],
    );
  }

  void test_typedef() async {
    await assertDiagnostics(
      r'''
typedef A = ({int a, int b});
''',
      [lint(12, 16)],
    );
  }

  void test_variable() async {
    await assertDiagnostics(
      r'''
void f() {
  // ignore: unused_local_variable
  final (int, int) x = (1, 2);
}
''',
      [lint(54, 10)],
    );
  }
}
