/// Validation for Skola24 identifiers.
library;

/// Maximum length of a Skola24 class code, in Unicode code points.
const int maxSkola24ClassCodeLength = 32;

/// Canonical pattern for a valid Skola24 class code.
///
/// Class codes are used in URLs, so they must be URL-safe without additional
/// escaping. Letters, digits, and the separators `-`, `_`, and `.` are
/// accepted; whitespace, path separators, and control characters are not.
final RegExp skola24ClassCodePattern = RegExp(
  r'^[\p{L}\p{N}._-]+(?![\s\S])',
  unicode: true,
);

/// Whether [classCode] satisfies the canonical Skola24 class-code contract.
bool isValidSkola24ClassCode(String classCode) {
  final normalized = classCode.trim();
  if (normalized.isEmpty) return false;
  if (normalized.runes.length > maxSkola24ClassCodeLength) return false;
  return skola24ClassCodePattern.hasMatch(normalized);
}

/// Canonical form of [classCode], or `null` when the input is invalid.
///
/// Trimming and case folding to the canonical lowercase form keeps URL
/// building predictable while preserving codes such as `Söder`.
String? canonicalSkola24ClassCode(String classCode) {
  final normalized = classCode.trim();
  if (!isValidSkola24ClassCode(normalized)) return null;
  return normalized;
}