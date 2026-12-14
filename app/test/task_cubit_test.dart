import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('tasks can be created, attached, completed and restored', () async {
    final cubit = TaskCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);

    final created = await cubit.addTask(
      const SchoolTask(
        id: '',
        title: 'Read chapter 4',
        linkKind: SchoolLinkKind.lesson,
        linkId: 'lesson-guid',
        linkTitle: 'Matematik',
      ),
    );

    expect(cubit.state, hasLength(1));
    expect(created.id, isNotEmpty);
    expect(cubit.tasksFor(SchoolLinkKind.lesson, 'lesson-guid'), hasLength(1));
    expect(cubit.openTasks, hasLength(1));

    await cubit.toggleTask(created.id);
    expect(cubit.state.single.done, isTrue);
    expect(cubit.openTasks, isEmpty);

    await cubit.restoreTasks([
      const SchoolTask(id: 'manual', title: 'Pack bag'),
      const SchoolTask(
        id: 'exam',
        title: 'Practice old exam',
        linkKind: SchoolLinkKind.test,
        linkId: 'activity-1',
        linkTitle: 'Fysik prov',
      ),
    ]);

    expect(cubit.state.map((task) => task.id), ['manual', 'exam']);
    expect(cubit.tasksFor(SchoolLinkKind.test, 'activity-1'), hasLength(1));
  });
}
