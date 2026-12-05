/// Sorts the named arguments of the Dart files given, or of the files in
/// the folders given: `dart run hardening:sort_arguments lib test`.
library;

import 'dart:io';

import 'package:hardening/src/cli/sort_file.dart';

void main(List<String> paths) {
  if (paths.isEmpty) {
    stderr.writeln('Usage: dart run hardening:sort_arguments <path>...');
    exitCode = 64;
    return;
  }
  var changed = 0;
  for (final file in paths.expand(_dartFiles)) {
    final source = file.readAsStringSync();
    final sorted = sortFile(source);
    if (sorted == source) continue;
    file.writeAsStringSync(sorted);
    changed++;
    stdout.writeln(file.path);
  }
  stdout.writeln('$changed files changed.');
}

/// The Dart files at [path]. Generated files are left out.
Iterable<File> _dartFiles(String path) {
  if (FileSystemEntity.isFileSync(path)) return [File(path)];
  return Directory(path)
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .where((file) => !file.path.endsWith('.g.dart'));
}
