/// One change of a source: a range, and the text that replaces it.
library;

import 'package:analyzer/source/source_range.dart';

/// Replaces [range] with [text].
extension type Edit._(({SourceRange range, String text}) _value) {
  Edit({
    required SourceRange range,
    required String text,
  }) : this._((range: range, text: text));

  SourceRange get range {
    return _value.range;
  }

  String get text {
    return _value.text;
  }
}
