/// Exceptions raised by the GTC package.
library;

/// Base exception for transport, protocol, and parsing failures.
class GtcException implements Exception {
  /// Creates a GTC exception.
  const GtcException(
    this.message, {
    this.statusCode,
    this.classCode,
    this.uri,
    this.cause,
  });

  /// Safe, human-readable failure description.
  final String message;

  /// HTTP status code, when the failure came from an HTTP response.
  final int? statusCode;

  /// Class code involved in the failure, when known.
  final String? classCode;

  /// Request URI involved in the failure, when known.
  final Uri? uri;

  /// Original error that caused this exception, when available.
  final Object? cause;

  @override
  String toString() => 'GtcException: $message';
}

/// A GTC request did not complete before its deadline.
final class GtcTimeoutException extends GtcException {
  /// Creates a timeout exception.
  const GtcTimeoutException(
    super.message, {
    super.statusCode,
    super.classCode,
    super.uri,
    super.cause,
  });

  @override
  String toString() => 'GtcTimeoutException: $message';
}

/// A GTC or proxy endpoint returned an unsuccessful HTTP status.
final class GtcHttpException extends GtcException {
  /// Creates an HTTP status exception.
  const GtcHttpException(
    super.message, {
    super.statusCode,
    super.classCode,
    super.uri,
    super.cause,
    this.errorCode,
  });

  /// Machine-readable error code returned by the upstream service, when known.
  final String? errorCode;

  @override
  String toString() => 'GtcHttpException: $message';
}

/// A GTC document did not pass structural validation.
final class GtcParseException extends GtcException {
  /// Creates a parse exception.
  const GtcParseException(
    super.message, {
    super.classCode,
    super.uri,
    super.cause,
    this.validationError,
  });

  /// Detailed validation reason, when available.
  final String? validationError;

  @override
  String toString() => 'GtcParseException: $message';
}
