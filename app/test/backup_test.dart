import 'package:flow/api/backup.dart';
import 'package:flow/models/school_task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an encrypted backup round-trips its contents', () async {
    final tasksJson = SchoolTask.encodeList([
      const SchoolTask(id: 'task-1', title: 'Read chapter 4'),
    ]);

    final bytes = await createEncryptedBackup(
      settingsJson: '{"locale":"sv"}',
      alarmsJson: '[]',
      tasksJson: tasksJson,
      password: 'correct horse battery staple',
    );

    final contents = await readEncryptedBackup(
      bytes,
      'correct horse battery staple',
    );

    expect(contents.settingsJson, '{"locale":"sv"}');
    expect(contents.alarmsJson, '[]');
    expect(
      SchoolTask.decodeList(contents.tasksJson).single.title,
      'Read chapter 4',
    );
  });

  test('a wrong password is rejected', () async {
    final bytes = await createEncryptedBackup(
      settingsJson: '{}',
      alarmsJson: '[]',
      tasksJson: SchoolTask.encodeList(const []),
      password: 'right',
    );

    await expectLater(
      readEncryptedBackup(bytes, 'wrong'),
      throwsA(isA<Exception>()),
    );
  });
}
