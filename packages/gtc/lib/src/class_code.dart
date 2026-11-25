/// Canonical validation rules for GTC class codes.
library;

/// Maximum length of a GTC class code, measured in Unicode code points.
const int maxGtcClassCodeLength = 32;

/// Canonical pattern for a valid GTC class code.
///
/// A valid code consists of one or more Unicode letters (`\p{L}`) or numbers
/// (`\p{N}`) and nothing else. The pattern matches the complete string, so
/// whitespace, punctuation, path separators, and control characters are
/// rejected.
final RegExp gtcClassCodePattern = RegExp(
  r'^[\p{L}\p{N}]+(?![\s\S])',
  unicode: true,
);

/// Whether [classCode] satisfies the canonical GTC class-code contract.
///
/// The code must match [gtcClassCodePattern] and contain no more than
/// [maxGtcClassCodeLength] Unicode code points. Length is not measured in
/// UTF-16 code units, so every Unicode code point counts as one character.
bool isValidGtcClassCode(String classCode) =>
    classCode.runes.length <= maxGtcClassCodeLength &&
    gtcClassCodePattern.hasMatch(classCode);
