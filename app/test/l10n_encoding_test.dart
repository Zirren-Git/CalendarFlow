import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the shipped localizations against a UTF-8 file being saved through a
/// single-byte code page, which shows ÅÄÖ as mojibake in the UI.
void main() {
  const files = <String>['app_en.arb', 'app_sv.arb'];

  test('the shipped localizations are valid UTF-8 without mojibake', () {
    for (final name in files) {
      final file = File('lib/l10n/$name');
      final bytes = file.readAsBytesSync();
      final text = utf8.decode(bytes);

      expect(
        text.startsWith('\ufeff'),
        isFalse,
        reason: '$name must be saved as UTF-8 without a BOM',
      );
      expect(
        jsonDecode(text),
        isA<Map<String, dynamic>>(),
        reason: '$name must be valid JSON',
      );
      expect(
        text.contains('\u251c'),
        isFalse,
        reason: '$name contains CP437 mojibake of a UTF-8 lead byte',
      );
      expect(
        text.contains('\u0393\u00c7\u00aa'),
        isFalse,
        reason: '$name contains a mangled ellipsis',
      );
    }

    final swedish = jsonDecode(
      utf8.decode(File('lib/l10n/app_sv.arb').readAsBytesSync()),
    ) as Map<String, dynamic>;
    expect(swedish['translate'], 'Översätt');
    expect(swedish['gtcSelectClass'], 'Välj en klass');
  });
}
