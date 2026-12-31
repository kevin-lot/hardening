// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/sorted_shows.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class SortedShowsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SortedShows();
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

  void test_exports_out_of_order() async {
    await assertDiagnostics(
      r'''
export 'a.dart' show C;
export 'a.dart' show B;
''',
      [lint(21, 1)],
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show C;
import 'a.dart' show B;
''');
  }

  void test_in_order() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show a;
import 'a.dart' show B;
import 'a.dart' show C;
''');
  }

  void test_other_prefix() async {
    await assertNoDiagnostics(r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show C;
import 'a.dart' as p show B;
''');
  }

  void test_out_of_order() async {
    await assertDiagnostics(
      r'''
// ignore_for_file: unused_import, unused_shown_name
import 'a.dart' show C;
import 'a.dart' show B;
''',
      [lint(74, 1)],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SortedShowsTest);
  });
}
