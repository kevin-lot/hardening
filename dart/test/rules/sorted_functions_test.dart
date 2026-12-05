// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/fixes/sort_functions.dart';
import 'package:hardening/src/rules/sorted_functions.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

/// [source] after the fix on the file, or on its first class.
String? fixed(String source, {bool inClass = false}) {
  final unit = parseString(content: source).unit;
  final container = inClass ? containers(unit)[1] : unit;
  final edits = sortFunctionsEdits(container, source);
  if (edits == null) return null;
  var text = source;
  // From the end: the offsets before stay right.
  for (final (range, replacement) in edits.reversed) {
    text = text.replaceRange(range.offset, range.end, replacement);
  }
  return text;
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SortedFunctionsTest);
  });

  group('the fix', () {
    test('keeps a file with a comment before a function as it is', () {
      expect(fixed('// Why b.\nvoid b() {}\n\nvoid a() {}\n'), isNull);
    });

    test('moves the doc and the annotations with a method', () {
      expect(
        fixed(
          'class C {\n  /// Bee.\n  @deprecated\n  void b() {}\n\n'
          '  int get x => 1;\n\n  void a() {}\n}\n',
          inClass: true,
        ),
        'class C {\n  void a() {}\n\n'
        '  int get x => 1;\n\n  /// Bee.\n  @deprecated\n  void b() {}\n}\n',
      );
    });

    test('sorts the functions of a file', () {
      expect(
        fixed('void c() {}\n\nvoid _b() {}\n\nvoid a() {}\n'),
        'void a() {}\n\nvoid _b() {}\n\nvoid c() {}\n',
      );
    });
  });
}

@reflectiveTest
class SortedFunctionsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SortedFunctions();
    super.setUp();
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(path, 'void b() {}\nvoid a() {}\n');
    await assertNoDiagnosticsInFile(path);
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void b() {}
void a() {}
''');
  }

  void test_getters_setters_and_operators_do_not_count() async {
    await assertNoDiagnostics(r'''
class C {
  int get z => 1;
  void a() {}
  bool operator ==(Object other) => false;
  set y(int value) {}
  void b() {}
}
''');
  }

  void test_methods_not_sorted() async {
    await assertDiagnostics(
      r'''
class C {
  void b() {}
  void a() {}
}
''',
      [lint(17, 1)],
    );
  }

  void test_private_names_sort_without_the_underscore() async {
    await assertNoDiagnostics(r'''
void a() {}
void _b() {}
void c() {}
''');
  }

  void test_top_level_not_sorted() async {
    await assertDiagnostics(
      r'''
void b() {}
void a() {}
''',
      [lint(5, 1)],
    );
  }
}
