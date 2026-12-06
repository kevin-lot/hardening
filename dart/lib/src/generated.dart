/// Finds the files that a tool writes: the rules do not check them.
library;

/// How many lines at the top of a file can hold the mark.
const _headerLines = 10;

/// A mark of a generated file in a comment: `GENERATED`, `DO NOT EDIT` or
/// `DO NOT MODIFY`. One mark is enough.
final _mark = RegExp(r'//.*(GENERATED|DO NOT (EDIT|MODIFY))');

/// The end of the name of a file that build_runner writes.
const _suffix = '.g.dart';

/// Whether the file at [path] is generated: its name first, then its mark.
/// The tool writes it again, so a change by hand does not help.
bool isGenerated({required String content, required String path}) {
  if (path.endsWith(_suffix)) return true;
  return content.split('\n').take(_headerLines).any(_mark.hasMatch);
}
