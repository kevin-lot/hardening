import 'package:hardening/src/cli/sort_file.dart';
import 'package:test/test.dart';

void main() {
  test('sorts every list of the file', () {
    expect(
      sortFile('''
void g() {
  f(b: 1, a: 2);
  f(z: 1, y: 2);
}
'''),
      '''
void g() {
  f(a: 2, b: 1);
  f(y: 2, z: 1);
}
''',
    );
  });

  test('sorts a list inside an argument of another list', () {
    expect(
      sortFile('void g() => f(b: f(d: 1, c: 2), a: 3);'),
      'void g() => f(a: 3, b: f(c: 2, d: 1));',
    );
  });

  test('keeps child last and a comment at the end of a line', () {
    const commented = 'void g() => f(b: 1, // why\n a: 2);';
    expect(sortFile(commented), commented);
    expect(
      sortFile('void g() => f(child: 1, a: 2);'),
      'void g() => f(a: 2, child: 1);',
    );
  });

  test('moves the comments above an argument with it', () {
    expect(
      sortFile('''
void g() => f(
  // Why b.
  b: 1,
  /* Why a, */
  // on two lines.
  a: 2,
);
'''),
      '''
void g() => f(
  /* Why a, */
  // on two lines.
  a: 2,
  // Why b.
  b: 1,
);
''',
    );
  });

  test('moves a comment inside an argument with it', () {
    expect(
      sortFile('''
void g() => f(
  b: () {
    // Why.
  },
  a: 2,
);
'''),
      '''
void g() => f(
  a: 2,
  b: () {
    // Why.
  },
);
''',
    );
  });

  test('keeps a list with a comment before its closing parenthesis', () {
    const commented = 'void g() => f(\n  b: 1,\n  a: 2,\n  // Last.\n);';
    expect(sortFile(commented), commented);
  });
}
