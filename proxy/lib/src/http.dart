import 'dart:convert';
import 'dart:io';

/// A transport-neutral request used by the proxy handler.
final class ProxyRequest {
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String? remoteAddress;
  final String? host;
  final String scheme;

  const ProxyRequest({
    required this.method,
    required this.uri,
    required this.headers,
    this.remoteAddress,
    this.host,
    this.scheme = 'http',
  });

  factory ProxyRequest.fromHttpRequest(HttpRequest request) {
    final headers = <String, String>{};
    request.headers.forEach((name, values) {
      headers[name.toLowerCase()] = values.join(', ');
    });

    return ProxyRequest(
      method: request.method,
      uri: request.uri,
      headers: headers,
      remoteAddress: request.connectionInfo?.remoteAddress.address,
      host: request.headers.value(HttpHeaders.hostHeader),
      scheme: request.uri.scheme.isEmpty ? 'http' : request.uri.scheme,
    );
  }

  String? header(String name) => headers[name.toLowerCase()];
}

/// A transport-neutral response returned by the proxy handler.
final class ProxyResponse {
  final int statusCode;
  final String body;
  final Map<String, String> headers;

  const ProxyResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });
}

/// Creates a JSON response with a stable error/body shape.
ProxyResponse jsonResponse(
  int statusCode,
  Map<String, Object?> body, {
  Map<String, String> headers = const {},
}) {
  return ProxyResponse(
    statusCode: statusCode,
    body: jsonEncode(body),
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'X-Content-Type-Options': 'nosniff',
      ...headers,
    },
  );
}

/// Creates the standard JSON error envelope.
ProxyResponse jsonError(
  int statusCode,
  String code,
  String message, {
  Map<String, String> headers = const {},
}) {
  return jsonResponse(statusCode, {
    'error': {'code': code, 'message': message},
  }, headers: headers);
}
