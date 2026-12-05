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

  test('keeps child last and a list with a comment as it is', () {
    const commented = 'void g() => f(b: 1, // why\n a: 2);';
    expect(sortFile(commented), commented);
    expect(
      sortFile('void g() => f(child: 1, a: 2);'),
      'void g() => f(a: 2, child: 1);',
    );
  });
}
