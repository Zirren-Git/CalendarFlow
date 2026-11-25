import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'handler.dart';
import 'http.dart';

/// Hosts the GTC proxy on a dart:io HTTP server.
final class GtcProxyServer {
  final HttpServer _server;
  final GtcProxyHandler handler;

  GtcProxyServer._(this._server, this.handler);

  static Future<GtcProxyServer> bind({
    required GtcProxyHandler handler,
    Object? address,
    int port = 8080,
  }) async {
    final server = await HttpServer.bind(
      address ?? InternetAddress.anyIPv4,
      port,
    );
    server.autoCompress = true;
    return GtcProxyServer._(server, handler);
  }

  int get port => _server.port;

  Uri get address {
    final host = _server.address.host;
    return Uri(scheme: 'http', host: host, port: _server.port);
  }

  Future<void> serve() async {
    await for (final request in _server) {
      unawaited(_handleRequest(request));
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final response = await handler.handle(
        ProxyRequest.fromHttpRequest(request),
      );
      await _writeResponse(request.response, response);
    } catch (_) {
      try {
        await _writeResponse(
          request.response,
          jsonError(
            500,
            'internal_error',
            'The proxy could not complete the request.',
          ),
        );
      } catch (_) {
        // The client may have disconnected before the response was written.
      }
    }
  }

  Future<void> _writeResponse(
    HttpResponse response,
    ProxyResponse proxyResponse,
  ) async {
    response.statusCode = proxyResponse.statusCode;
    proxyResponse.headers.forEach(response.headers.set);
    response.headers.contentLength = utf8.encode(proxyResponse.body).length;
    if (proxyResponse.body.isNotEmpty) {
      response.write(proxyResponse.body);
    }
    await response.close();
  }

  Future<void> close({bool force = false}) => _server.close(force: force);
}
