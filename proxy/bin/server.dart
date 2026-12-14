import 'dart:io';

import 'package:flow_gtc_proxy/flow_gtc_proxy.dart';

const String _healthCheckArgument = '--health-check';
const Duration _healthCheckTimeout = Duration(seconds: 4);

Future<void> main(List<String> arguments) async {
  if (arguments.length == 1 && arguments.single == _healthCheckArgument) {
    exitCode = await _runHealthCheck() ? 0 : 1;
    return;
  }

  if (arguments.isNotEmpty) {
    stderr.writeln('Usage: gtc-proxy [--health-check]');
    exitCode = 64;
    return;
  }

  try {
    final config = ProxyConfig.fromEnvironment(Platform.environment);
    final upstream = PackageGtcUpstream(timeout: config.upstreamTimeout);
    final skola24Upstream = PackageSkola24Upstream(
      host: config.skola24Host,
      schoolName: config.skola24SchoolName,
    );
    final handler = GtcProxyHandler(
      upstream: upstream,
      config: config,
      skola24Upstream: skola24Upstream,
    );
    final server = await GtcProxyServer.bind(
      handler: handler,
      address: _resolveAddress(config.host),
      port: config.port,
    );

    stdout.writeln(
      'flow_gtc_proxy listening on ${server.address} '
      '(port ${server.port})',
    );

    try {
      await server.serve();
    } finally {
      upstream.close();
      skola24Upstream.close();
    }
  } on FormatException catch (error) {
    stderr.writeln('Invalid configuration: ${error.message}');
    exitCode = 64;
  } catch (error) {
    stderr.writeln('Could not start flow_gtc_proxy: $error');
    exitCode = 1;
  }
}

Future<bool> _runHealthCheck() async {
  try {
    final config = ProxyConfig.fromEnvironment(Platform.environment);
    return await _requestHealth(config.port).timeout(_healthCheckTimeout);
  } catch (error) {
    stderr.writeln('Health check failed: $error');
    return false;
  }
}

Future<bool> _requestHealth(int port) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
  try {
    final request = await client.getUrl(
      Uri(scheme: 'http', host: '127.0.0.1', port: port, path: '/health'),
    );
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode == HttpStatus.ok;
  } finally {
    client.close(force: true);
  }
}

Object _resolveAddress(String host) {
  final parsed = InternetAddress.tryParse(host);
  return parsed ?? host;
}
