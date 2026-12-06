import 'package:hardening/src/cli/fix_file.dart';
import 'package:test/test.dart';

void main() {
  test('applies the three fixes to one file', () {
    expect(
      fixFile('''
void b(int x) {
  if (x > 0) {
    return;
  } else {
    f(z: 1, a: 2);
  }
}

void a() {}
''', path: 'a.dart'),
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
  });

  test('drops an else inside an else', () {
    expect(
      fixFile('''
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
''', path: 'a.dart'),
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
  });

  test('keeps an else after a branch that does not leave', () {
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
  });

  test('leaves a generated file as it is', () {
    const source = 'void b() {}\nvoid a() {}\n';
    expect(fixFile(source, path: 'lib/a.g.dart'), source);
  });

  test('orders a file and the classes in it', () {
    expect(
      fixFile('''
bool f() => true;

class B {
  void m() {}
  final int x = 1;
}

const a = 1;

class A {
  void n() {}
  A();
}
''', path: 'a.dart'),
      '''
const a = 1;

bool f() => true;

class A {
  A();
  void n() {}
}

class B {
  final int x = 1;
  void m() {}
}
''',
    );
  });

  test('sorts the methods of a class, public then private', () {
    expect(
      fixFile('''
class C {
  void _c() {}
  void b() {}
  void a() {}
}
''', path: 'a.dart'),
      '''
class C {
  void a() {}
  void b() {}
  void _c() {}
}
''',
    );
  });
}
