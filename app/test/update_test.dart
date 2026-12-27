import 'package:flow/api/update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('compareVersions', () {
    test('newer major wins', () {
      expect(compareVersions('5.8.0', '5.7.1'), greaterThan(0));
    });

    test('older minor loses', () {
      expect(compareVersions('5.7.2', '5.8.0'), lessThan(0));
    });

    test('equal versions compare zero', () {
      expect(compareVersions('5.7.1', '5.7.1'), 0);
    });

    test('missing segments count as zero', () {
      expect(compareVersions('5.8', '5.8.0'), 0);
      expect(compareVersions('6', '5.9.9'), greaterThan(0));
    });

    test('leading v is tolerated', () {
      expect(compareVersions('v5.8.0', '5.7.1'), greaterThan(0));
    });
  });

  group('parseUpdateResponse', () {
    Map<String, dynamic> release({
      String tag = 'v5.8.0',
      List<Map<String, String>>? assets,
    }) {
      return {
        'tag_name': tag,
        'body': 'Changelog text',
        'assets': assets ??
            [
              {'name': 'flow-android-5.8.0.apk', 'browser_download_url': 'https://x/apk'},
              {
                'name': 'flow-windows-setup-5.8.0.exe',
                'browser_download_url': 'https://x/setup.exe',
              },
            ],
      };
    }

    test('picks the windows installer and strips the v', () {
      final update = parseUpdateResponse(release(), '5.7.1');
      expect(update, isNotNull);
      expect(update!.version, '5.8.0');
      expect(update.changelog, 'Changelog text');
      expect(update.downloadUrl, 'https://x/setup.exe');
    });

    test('ignores releases that are not newer', () {
      expect(parseUpdateResponse(release(tag: 'v5.7.1'), '5.7.1'), isNull);
      expect(parseUpdateResponse(release(tag: 'v5.7.0'), '5.7.1'), isNull);
    });

    test('ignores releases without a windows installer', () {
      final json = release(assets: [
        {'name': 'flow-android-5.8.0.apk', 'browser_download_url': 'https://x/apk'},
      ]);
      expect(parseUpdateResponse(json, '5.7.1'), isNull);
    });

    test('ignores malformed payloads', () {
      expect(parseUpdateResponse({'tag_name': ''}, '5.7.1'), isNull);
      expect(parseUpdateResponse({'assets': 'no'}, '5.7.1'), isNull);
    });
  });
}
