import 'package:hardening/src/cli/fix_file.dart';
import 'package:test/test.dart';

void main() {
  test(
    'applies the three fixes to one file',
    () {
      expect(
        fixFile(
          '''
void b(int x) {
  if (x > 0) {
    return;
  } else {
    f(z: 1, a: 2);
  }
}

void a() {}
''',
          path: 'a.dart',
        ),
        '''
void a() {}

void b(int x) {
  if (x > 0) {
    return;
  }
  f(a: 2, z: 1);
}
''',
      );
    },
  );

  test(
    'writes one import for each name, in order',
    () {
      expect(
        fixFile(
          '''
import 'a.dart' show B;
import 'a.dart'
    if (dart.library.io) 'c.dart'
    as p
    show d, _e, C;
import 'a.dart' show A;
import 'c.dart'; // Why.
import 'b.dart' show b;
import 'b.dart' show c, a;
export 'a.dart' show B, A;
''',
          path: 'x.dart',
        ),
        '''
import 'a.dart' show B;
import 'a.dart'
    if (dart.library.io) 'c.dart'
    as p
    show C;
import 'a.dart'
    if (dart.library.io) 'c.dart'
    as p
    show d;
import 'a.dart'
    if (dart.library.io) 'c.dart'
    as p
    show _e;
import 'a.dart' show A;
import 'c.dart'; // Why.
import 'b.dart' show a;
import 'b.dart' show b;
import 'b.dart' show c;
export 'a.dart' show A;
export 'a.dart' show B;
''',
      );
    },
  );

  test(
    'keeps the imports that it cannot split or sort',
    () {
      for (final source in [
        "import 'a.dart' hide B, A;\n",
        "import 'a.dart' deferred as p show B, A;\n",
        "import 'a.dart' show B, A hide B;\n",
        "import 'a.dart' show B, /* Why. */ A;\n",
        "@Deprecated('')\nimport 'a.dart' show B, A;\n",
        "// ignore: implementation_imports\nimport 'a.dart' show B, A;\n",
        "import 'a.dart' show B, A; // ignore: implementation_imports\n",
        "// ignore: hardening/one_import\nimport 'a.dart' show B, A;\n",
        "import 'a.dart' show B;\n// Why.\nimport 'a.dart' show A;\n",
        "import 'a.dart' show B /* Why. */;\nimport 'a.dart' show A;\n",
        "import 'a.dart' show B; // Why.\nimport 'a.dart' show A;\n",
        "// Why.\nimport 'a.dart' show B;\nimport 'a.dart' show A;\n",
        "/* Why.\n */\nimport 'a.dart' show B;\nimport 'a.dart' show A;\n",
        "// ignore: hardening/sorted_shows\nimport 'a.dart' show B;\n"
            "import 'a.dart' show A;\n",
      ]) {
        expect(fixFile(source, path: 'x.dart'), source);
      }
    },
  );

  test(
    'drops an else inside an else',
    () {
      expect(
        fixFile(
          '''
void f(int x) {
  if (x > 1) {
    return;
  } else {
    if (x > 0) {
      return;
    } else {
      g();
    }
  }
}
''',
          path: 'a.dart',
        ),
        '''
void f(int x) {
  if (x > 1) {
    return;
  }
  if (x > 0) {
    return;
  }
  g();
}
''',
      );
    },
  );

  test(
    'keeps an else after a branch that does not leave',
    () {
      const source = '''
void f(int x) {
  if (x > 0) {
    g();
  } else {
    h();
  }
}
''';
      expect(fixFile(source, path: 'a.dart'), source);
    },
  );

  test(
    'leaves a generated file as it is',
    () {
      const source = 'void b() {}\nvoid a() {}\n';
      expect(
        fixFile(source, path: 'lib/a.g.dart'),
        source,
      );
    },
  );

  test(
    'orders a file and the classes in it',
    () {
      expect(
        fixFile(
          '''
bool f() {
  return true;
}

class B {
  void m() {}
  final int x = 1;
}

const a = 1;

class A {
  void n() {}
  A();
}
''',
          path: 'a.dart',
        ),
        '''
const a = 1;

class A {
  A();

  void n() {}
}

class B {
  final int x = 1;

  void m() {}
}

bool f() {
  return true;
}
''',
      );
    },
  );

  test(
    'keeps what an ignore comment turns off',
    () {
      const forFile =
          '// ignore_for_file: hardening/declaration_order\n'
          'class C {\n  void m() {}\n  final int x = 1;\n}\n';
      expect(
        fixFile(forFile, path: 'a.dart'),
        forFile,
      );
      const forLine =
          'void f({int? b, int? a,}) {}\n\n'
          '// The order of the protocol.\n'
          '// ignore: hardening/sorted_parameters\n'
          'void g({int? d, int? c,}) {}\n';
      expect(
        fixFile(forLine, path: 'a.dart'),
        forLine.replaceFirst('int? b, int? a', 'int? a, int? b'),
      );
    },
  );

  test(
    'sorts the methods of a class, public then private',
    () {
      expect(
        fixFile(
          '''
class C {
  void _c() {}
  void b() {}
  void a() {}
}
''',
          path: 'a.dart',
        ),
        '''
class C {
  void a() {}
  void b() {}

  void _c() {}
}
''',
      );
    },
  );

  test(
    'applies only the fixes of the rules given',
    () {
      const source = '''
void b() {}
void a(bool c) {
  if (c) {
    return;
  } else {
    b();
  }
}
''';
      expect(
        fixFile(source, path: 'a.dart', rules: {}),
        source,
      );
      final fixed = fixFile(
        source,
        path: 'a.dart',
        rules: {'no_else'},
      );
      expect(fixed, isNot(contains('else')));
      expect(fixed, startsWith('void b()'));
    },
  );

  test(
    'cuts a comment over 120 characters between two words',
    () {
      final words = 'abcd ' * 22;
      expect(
        fixFile(
          '/// ${words}abcd efgh\n// ignore: b\nvoid f() {}\n',
          path: 'a.dart',
        ),
        '/// ${words}abcd\n/// efgh\n// ignore: b\nvoid f() {}\n',
      );
      final indented = 'class A {\n  // ${words}abcd\n  // efgh ijkl\n  void f() {}\n}\n';
      expect(
        fixFile(indented, path: 'a.dart'),
        indented,
      );
      expect(
        fixFile(
          'class A {\n  // ${words}abcd efgh\n  // ijkl\n  void f() {}\n}\n',
          path: 'a.dart',
        ),
        'class A {\n  // ${words}abcd\n  // efgh ijkl\n  void f() {}\n}\n',
      );
    },
  );

  test(
    'keeps a wide comment that it cannot cut',
    () {
      final words = 'abcd ' * 23;
      for (final comment in [
        '// $words${words}abcd',
        '// ${words}a - abcd',
        '// - ${words}abcd',
        '/* ${words}abcd */',
        '// ${words}abcd\n//',
        '// ignore: hardening/short_comments, why\n// ${words}abcd',
      ]) {
        final source = '$comment\nvoid f() {}\n';
        expect(fixFile(source, path: 'a.dart'), source);
      }
    },
  );
}
