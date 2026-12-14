/// Utilities for the Skola24 widget page that establishes an API session.
library;

/// Regular expression for the `<nova-widget>` scope attribute.
final RegExp _scopePattern = RegExp(
  r'<nova-widget[^>]*\bscope="([^"]+)"',
  caseSensitive: false,
);

/// Extracts the API scope from the widget page HTML.
///
/// The page renders a `<nova-widget>` element whose `scope` attribute is the
/// value every API call must send in its `X-Scope` header. `null` is returned
/// when the attribute is missing so callers can report a broken page.
String? parseSkola24Scope(String html) {
  final match = _scopePattern.firstMatch(html);
  if (match == null) return null;
  final scope = match.group(1);
  if (scope == null || scope.isEmpty) return null;
  return scope;
}