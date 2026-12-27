// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/typed_identifier.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class TypedIdentifierTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = TypedIdentifier();
    super.setUp();
  }

  void test_class_type() async {
    await assertNoDiagnostics(r'''
class ItunesId {}
void f(ItunesId podcastId) {}
''');
  }

  void test_extension_type() async {
    await assertNoDiagnostics(r'''
extension type const ItunesId(int id) {}
ItunesId? podcastId;
''');
  }

  void test_field() async {
    await assertDiagnostics(
      r'''
class C {
  C(this.podcastId);

  final int podcastId;
}
''',
      [lint(44, 9)],
    );
  }

  void test_field_without_a_written_type() async {
    await assertDiagnostics(
      r'''
final channelId = 'news';
''',
      [lint(6, 9)],
    );
  }

  void test_future() async {
    await assertDiagnostics(
      r'''
Future<int?> findId() async => null;
''',
      [lint(13, 6)],
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f(int podcastId) {}
''');
  }

  void test_getter() async {
    await assertDiagnostics(
      r'''
class C {
  String get id => '';
}
''',
      [lint(23, 2)],
    );
  }

  void test_local_variable() async {
    await assertNoDiagnostics(r'''
void f() {
  final podcastId = 1;
  print(podcastId);
}
''');
  }

  void test_name_that_is_not_an_identifier() async {
    await assertNoDiagnostics(r'''
const GRID = 1;
void f(int grid, bool isValid, int idle) {}
''');
  }

  void test_named_parameter() async {
    await assertDiagnostics(
      r'''
void f({required Uri feedId, dynamic podcast_id}) {}
''',
      [lint(21, 6), lint(37, 10)],
    );
  }

  void test_nullable_parameter() async {
    await assertDiagnostics(
      r'''
void f(String? feedId) {}
''',
      [lint(15, 6)],
    );
  }

  void test_override() async {
    await assertNoDiagnostics(r'''
abstract class A {
  void f(covariant Object x);
}
class B extends A {
  @override
  void f(int podcastId) {}
}
''');
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(TypedIdentifierTest);
  });
}
