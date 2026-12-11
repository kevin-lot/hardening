/// Applies the automatic fixes of Hardening to the Dart files given, or to
/// the files in the folders given: `dart run hardening:fix-code lib test`.
library;

import 'dart:io';

import 'package:hardening/src/cli/fix_file.dart';

void main(List<String> paths) {
  if (paths.isEmpty) {
    stderr.writeln('Usage: dart run hardening:fix-code <path>...');
    exitCode = 64;
    return;
  }
  var changed = 0;
  for (final file in paths.expand(_dartFiles)) {
    final source = file.readAsStringSync();
    final fixed = fixFile(source, path: file.path);
    if (fixed == source) continue;
    file.writeAsStringSync(fixed);
    changed++;
    stdout.writeln(file.path);
  }
  stdout.writeln('$changed files changed.');
}

/// The Dart files at [path]. [fixFile] leaves generated files as they are.
Iterable<File> _dartFiles(String path) {
  if (FileSystemEntity.isFileSync(path)) return [File(path)];
  return Directory(path)
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'));
}
