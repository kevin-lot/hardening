// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/no_show_of_all_names.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class NoShowOfAllNamesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoShowOfAllNames();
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

  void test_all_names() async {
    await assertDiagnostics(
      r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show a;
import 'a.dart' show B;
import 'a.dart' show C;
''',
      [lint(60, 8)],
    );
  }

  void test_condition() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' if (dart.library.io) 'a.dart' show a;
import 'a.dart' if (dart.library.io) 'a.dart' show B;
import 'a.dart' if (dart.library.io) 'a.dart' show C;
''');
  }

  void test_export() async {
    await assertDiagnostics(
      r'''
export 'a.dart' show a;
export 'a.dart' show B;
export 'a.dart' show C;
''',
      [lint(7, 8)],
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show a;
import 'a.dart' show B;
import 'a.dart' show C;
''');
  }

  void test_missing_file() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: uri_does_not_exist
import 'missing.dart' show A;
''');
  }

  void test_not_all_names() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show a;
import 'a.dart' show B;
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
    defineReflectiveTests(NoShowOfAllNamesTest);
  });
}
