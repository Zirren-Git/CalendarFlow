import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' hide Sha256;
import 'package:cryptography/cryptography.dart';

/// Version and magic for an encrypted Flux backup.
///
/// The magic is ASCII, so a damaged file is rejected before any password work
/// is done. Everything after the magic is AES-256-GCM.
const String backupMagic = 'FLUXBAK1';
const int backupNonceLength = 12;
const int backupMacLength = 16;

/// Decrypted contents of a backup.
class BackupContents {
  const BackupContents({
    required this.settingsJson,
    required this.alarmsJson,
    required this.tasksJson,
    this.databaseBytes,
  });

  final String settingsJson;
  final String alarmsJson;
  final String tasksJson;
  final Uint8List? databaseBytes;

  bool get hasDatabase => databaseBytes != null;
}

/// Builds a compressed, encrypted backup file.
///
/// The archive is created in memory first, then encrypted with a password.
/// AES-GCM is used because it authenticates the file: a wrong password or a
/// modified byte fails the restore instead of writing damaged data.
Future<Uint8List> createEncryptedBackup({
  required String settingsJson,
  required String alarmsJson,
  required String tasksJson,
  Uint8List? databaseBytes,
  required String password,
}) async {
  if (password.isEmpty) {
    throw ArgumentError.value(password, 'password', 'Must not be empty');
  }
  final archive = Archive();
  void addFile(String name, List<int> data) {
    archive.addFile(ArchiveFile.bytes(name, data));
  }

  addFile(
    'backup.json',
    utf8.encode(
      jsonEncode({
        'version': 1,
        'createdAt': DateTime.now().toIso8601String(),
        'settings': settingsJson,
      }),
    ),
  );
  addFile('alarms.json', utf8.encode(alarmsJson));
  addFile('tasks.json', utf8.encode(tasksJson));
  if (databaseBytes != null) {
    addFile('local.db', databaseBytes);
  }

  final zip = ZipEncoder().encode(archive);
  final algorithm = AesGcm.with256bits();
  final secretKey = await _secretKey(algorithm, password);
  final box = await algorithm.encrypt(zip, secretKey: secretKey);
  final output = BytesBuilder(copy: false);
  output.add(utf8.encode(backupMagic));
  output.add(box.nonce);
  output.add(box.mac.bytes);
  output.add(box.cipherText);
  return output.takeBytes();
}

/// Reads and decrypts a backup created by [createEncryptedBackup].
Future<BackupContents> readEncryptedBackup(
  Uint8List bytes,
  String password,
) async {
  if (password.isEmpty) {
    throw ArgumentError.value(password, 'password', 'Must not be empty');
  }
  final headerLength =
      utf8.encode(backupMagic).length + backupNonceLength + backupMacLength;
  if (bytes.length < headerLength) {
    throw const FormatException('The backup file is too short.');
  }
  final magicLength = utf8.encode(backupMagic).length;
  final magic = utf8.decode(bytes.sublist(0, magicLength));
  if (magic != backupMagic) {
    throw const FormatException('This is not a CalendarFlow backup file.');
  }
  final nonce = bytes.sublist(magicLength, magicLength + backupNonceLength);
  final mac = bytes.sublist(magicLength + backupNonceLength, headerLength);
  final cipherText = bytes.sublist(headerLength);
  final algorithm = AesGcm.with256bits();
  final secretKey = await _secretKey(algorithm, password);
  final zip = await algorithm.decrypt(
    SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
    secretKey: secretKey,
  );

  final archive = ZipDecoder().decodeBytes(zip);
  String readText(String name) {
    final file = archive.findFile(name);
    if (file == null) return '[]';
    return utf8.decode(file.content as List<int>);
  }

  final manifest = jsonDecode(readText('backup.json')) as Map<String, dynamic>;
  final settings = manifest['settings'];
  final database = archive.findFile('local.db');
  return BackupContents(
    settingsJson: settings is String ? settings : '{}',
    alarmsJson: readText('alarms.json'),
    tasksJson: readText('tasks.json'),
    databaseBytes: database?.content,
  );
}

Future<SecretKey> _secretKey(Cipher algorithm, String password) async {
  final digest = await Sha256().hash(utf8.encode(password));
  return algorithm.newSecretKeyFromBytes(digest.bytes);
}
