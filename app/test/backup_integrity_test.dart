import 'dart:typed_data';

import 'package:flow/api/backup.dart';
import 'package:flow/models/school_task.dart';
import 'package:flutter_test/flutter_test.dart';

/// A payload big enough that a bug in how the archive is chunked or copied
/// would show up as truncation rather than as an outright failure.
Uint8List _databaseBytes() {
  final bytes = Uint8List(70000);
  for (var index = 0; index < bytes.length; index++) {
    bytes[index] = index % 251;
  }
  return bytes;
}

Future<Uint8List> _backup({
  String password = 'right',
  Uint8List? databaseBytes,
}) => createEncryptedBackup(
  settingsJson: '{"locale":"sv"}',
  alarmsJson: '[]',
  tasksJson: SchoolTask.encodeList(const []),
  password: password,
  databaseBytes: databaseBytes,
);

void main() {
  test('the database survives the round trip intact', () async {
    final database = _databaseBytes();
    final bytes = await _backup(databaseBytes: database);

    final contents = await readEncryptedBackup(bytes, 'right');

    expect(contents.databaseBytes, isNotNull);
    expect(contents.databaseBytes, equals(database));
    // Length and content separately, so a truncation cannot hide behind a
    // comparison that stops at the shorter of the two.
    expect(contents.databaseBytes!.length, database.length);
  });

  test('a backup without a database reads back without one', () async {
    final contents = await readEncryptedBackup(await _backup(), 'right');

    expect(contents.databaseBytes, isNull);
    expect(contents.settingsJson, '{"locale":"sv"}');
  });

  test('a modified byte is rejected rather than restored', () async {
    final bytes = await _backup(databaseBytes: _databaseBytes());
    // The authentication tag covers the cipher text, so flipping one byte of
    // the archive must fail the restore instead of writing damaged data.
    bytes[bytes.length - 1] ^= 0xFF;

    await expectLater(
      readEncryptedBackup(bytes, 'right'),
      throwsA(isA<Exception>()),
    );
  });

  test('a flipped byte in the tag itself is rejected', () async {
    final bytes = await _backup();
    // Header is magic + nonce + mac, so this lands inside the tag.
    bytes[10] ^= 0x01;

    await expectLater(
      readEncryptedBackup(bytes, 'right'),
      throwsA(isA<Exception>()),
    );
  });

  test('a truncated file is rejected', () async {
    final bytes = await _backup();

    // The truncation removes part of the cipher text, so it is the
    // authentication check that rejects it rather than the length check.
    // The type belongs to the crypto library, so only the rejection is pinned.
    await expectLater(
      readEncryptedBackup(bytes.sublist(0, bytes.length - 20), 'right'),
      throwsA(isA<Exception>()),
    );
  });

  test('a file that is not a backup at all is rejected', () async {
    final random = Uint8List(64);
    for (var index = 0; index < random.length; index++) {
      random[index] = index % 256;
    }

    await expectLater(
      readEncryptedBackup(random, 'right'),
      throwsA(isA<FormatException>()),
    );
  });

  test('an empty password is refused when writing and when reading', () async {
    await expectLater(
      createEncryptedBackup(
        settingsJson: '{}',
        alarmsJson: '[]',
        tasksJson: SchoolTask.encodeList(const []),
        password: '',
      ),
      throwsA(isA<ArgumentError>()),
    );

    await expectLater(
      readEncryptedBackup(await _backup(), ''),
      throwsA(isA<ArgumentError>()),
    );
  });
}
