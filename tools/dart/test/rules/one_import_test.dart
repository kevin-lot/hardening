// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/one_import.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class OneImportTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = OneImport();
    super.setUp();
    newFile(
      '$testPackageLibPath/a.dart',
      '''
int get a => 0;
set a(int value) {}
int _hidden = 0;
class B {}
class C {}
''',
    );
  }

  void test_deferred() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' deferred as p show B, C;
''');
  }

  void test_export_list() async {
    await assertDiagnostics(
      r'''
export 'a.dart' show B, C;
''',
      [lint(0, 6)],
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show B, C;
''');
  }

  void test_hide_list() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' hide B, C;
''');
  }

  void test_list() async {
    await assertDiagnostics(
      r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show B, C;
''',
      [lint(53, 6)],
    );
  }

  void test_one_name_for_each_line() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show B;
import 'a.dart' show C;
''');
  }

  void test_without_show() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart';
''');
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(OneImportTest);
  });
}
