/// Finds the files that a tool writes: the rules do not check them.
library;

/// The mark of a generated file, such as `// GENERATED CODE - DO NOT MODIFY`.
final _mark = RegExp(r'//.*GENERATED.*DO NOT (EDIT|MODIFY)');

/// How many lines at the top of a file can hold the mark.
const _headerLines = 10;

/// Whether [content] is a generated file. The tool writes it again, so a
/// change by hand or a diagnostic in it does not help.
bool isGenerated(String content) =>
    content.split('\n').take(_headerLines).any(_mark.hasMatch);
