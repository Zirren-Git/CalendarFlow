import 'package:flow/api/storage/gtc/client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the web proxy defaults to the same-origin API route', () {
    expect(gtcProxyUrl, '/api/gtc');
    expect(
      resolveGtcProxyUri(
        baseUri: Uri.parse('https://app.example.test/calendar'),
      ),
      Uri.parse('https://app.example.test/api/gtc'),
    );
  });

  test('an absolute proxy URL is used without the application origin', () {
    expect(
      resolveGtcProxyUri(
        proxyUrl: 'https://proxy.example.test/api/gtc',
        baseUri: Uri.parse('https://app.example.test/calendar'),
      ),
      Uri.parse('https://proxy.example.test/api/gtc'),
    );
  });

  test('proxy URLs must resolve to the canonical API base', () {
    expect(
      () => resolveGtcProxyUri(
        proxyUrl: 'https://proxy.example.test/custom',
        baseUri: Uri.parse('https://app.example.test/'),
      ),
      throwsArgumentError,
    );
    expect(
      () => resolveGtcProxyUri(
        proxyUrl: 'https://user:password@proxy.example.test/api/gtc',
        baseUri: Uri.parse('https://app.example.test/'),
      ),
      throwsArgumentError,
    );
  });
}
