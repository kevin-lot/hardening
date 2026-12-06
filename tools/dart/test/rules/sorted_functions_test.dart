// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/fixes/sort_functions.dart';
import 'package:hardening/src/rules/sorted_functions.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SortedFunctionsTest);
  });

  group('the fix', () {
    test('keeps a file with a comment before a function as it is', () {
      expect(_fixed('// Why b.\nvoid b() {}\n\nvoid a() {}\n'), isNull);
    });

    test('moves the doc and the annotations with a method', () {
      expect(
        _fixed(
          'class C {\n  /// Bee.\n  @deprecated\n  void b() {}\n\n'
          '  int get x => 1;\n\n  void a() {}\n}\n',
          inClass: true,
        ),
        'class C {\n  void a() {}\n\n'
        '  /// Bee.\n  @deprecated\n  void b() {}\n\n  int get x => 1;\n}\n',
      );
    });

    test('puts the static methods first', () {
      expect(
        _fixed(
          'class C {\n  void a() {}\n\n  static void b() {}\n}\n',
          inClass: true,
        ),
        'class C {\n  static void b() {}\n\n  void a() {}\n}\n',
      );
    });

    test('sorts the functions of a file', () {
      expect(
        _fixed('void c() {}\n\nvoid _b() {}\n\nvoid a() {}\n'),
        'void a() {}\n\nvoid c() {}\n\nvoid _b() {}\n',
      );
    });
  });
}

/// [source] after the fix on the file, or on its first class.
String? _fixed(String source, {bool inClass = false}) {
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

@reflectiveTest
class SortedFunctionsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SortedFunctions();
    super.setUp();
  }

  void test_abstract_then_override_then_public() async {
    await assertNoDiagnostics(r'''
abstract class C {
  void b();
  @override
  String toString() => '';
  void a() {}
}
''');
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

  void test_getter_and_setter_stay_together() async {
    await assertNoDiagnostics(r'''
class C {
  int get x => 1;
  set x(int value) {}
  void y() {}
}
''');
  }

  void test_getters_setters_and_operators_are_sorted() async {
    await assertDiagnostics(
      r'''
class C {
  int get z => 1;
  void a() {}
}
''',
      [lint(20, 1)],
    );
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

  void test_private_after_public() async {
    await assertDiagnostics(
      r'''
void _a() {}
void b() {}
''',
      [lint(5, 2)],
    );
  }

  void test_public_after_override() async {
    await assertDiagnostics(
      r'''
class C {
  void a() {}
  @override
  String toString() => '';
}
''',
      [lint(17, 1)],
    );
  }

  void test_public_then_private() async {
    await assertNoDiagnostics(r'''
void b() {}
void c() {}
void _a() {}
''');
  }

  void test_static_private_before_instance() async {
    await assertNoDiagnostics(r'''
class C {
  static void b() {}
  static void _a() {}
  void a() {}
  void _b() {}
}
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
