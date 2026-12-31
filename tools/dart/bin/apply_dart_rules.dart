/// Corrects the files and folders given with the Dart rules of Hardening:
/// `dart run hardening:apply_dart_rules [--rules=no_else,one_import] lib test`.
library;

import 'dart:io';

import 'package:hardening/src/cli/fix_file.dart';

const _rulesOption = '--rules=';

void main(List<String> arguments) {
  final paths = [
    for (final argument in arguments)
      if (!argument.startsWith(_rulesOption)) argument,
  ];
  final rules = _rules(arguments);
  if (paths.isEmpty) {
    stderr.writeln('Usage: dart run hardening:apply_dart_rules [--rules=<rule>,...] <path>...');
    exitCode = 64;
    return;
  }
  var changed = 0;
  for (final file in paths.expand(_dartFiles)) {
    final source = file.readAsStringSync();
    final fixed = fixFile(source, path: file.path, rules: rules);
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
  return Directory(path).listSync(recursive: true).whereType<File>().where((file) => file.path.endsWith('.dart'));
}

/// The rules of the option, or null without it: each fix runs.
Set<String>? _rules(List<String> arguments) {
  for (final argument in arguments) {
    if (!argument.startsWith(_rulesOption)) continue;
    return argument.substring(_rulesOption.length).split(',').toSet();
  }
  return null;
}
