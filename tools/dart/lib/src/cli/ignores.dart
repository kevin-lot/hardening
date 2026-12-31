/// Finds the `ignore` comments of Hardening rules, as the analyzer does.
library;

/// Whether an `ignore` comment turns [rule] off at [offset] of [text]: one for
/// the file, one on the line of [offset], or one on the line above.
bool isIgnored({
  required int offset,
  required String rule,
  required String text,
}) {
  final name = RegExp.escape('hardening/$rule');
  if (RegExp('//\\s*ignore_for_file:.*\\b$name\\b').hasMatch(text)) return true;
  final start = offset == 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;
  final end = text.indexOf('\n', offset);
  final line = text.substring(start, end == -1 ? text.length : end);
  final above = start == 0
      ? ''
      : text.substring(
          text.lastIndexOf('\n', start - 2) + 1,
          start,
        );
  final ignore = RegExp('//\\s*ignore:.*\\b$name\\b');
  return ignore.hasMatch(line) || ignore.hasMatch(above);
}
