import 'package:flutter_test/flutter_test.dart';
import 'package:let_note/data/repositories/task_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late TaskRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    // Mirror the production schema for the columns the repository touches.
    await db.execute('''CREATE TABLE productivity_tasks (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
      due_date TEXT, priority INTEGER NOT NULL DEFAULT 1, is_done INTEGER NOT NULL DEFAULT 0,
      parent_id TEXT, workspace_id TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
      completed_at TEXT, estimated_minutes INTEGER
    )''');
    repository = TaskRepository(Future.value(db));
  });

  tearDown(() => db.close());

  Future<Map<String, Object?>> row(String id) async => (await db.query(
    'productivity_tasks',
    where: 'id = ?',
    whereArgs: [id],
  )).single;

  test('addTask persists title, due date, priority and workspace', () async {
    final id = await repository.addTask(
      title: '  Write report  ',
      dueDate: DateTime(2026, 3, 4, 9),
      priority: taskPriorityHigh,
      workspaceId: 'workspace-work',
    );

    final task = await row(id);
    expect(task['title'], 'Write report');
    expect(task['priority'], taskPriorityHigh);
    expect(task['workspace_id'], 'workspace-work');
    expect(task['is_done'], 0);
    expect(DateTime.parse(task['due_date'] as String), DateTime(2026, 3, 4, 9));
  });

  test('updateTask renames, reprioritizes and clears the due date', () async {
    final id = await repository.addTask(
      title: 'Draft',
      description: 'first pass',
      dueDate: DateTime(2026, 1, 1),
    );

    await repository.updateTask(
      id,
      title: 'Final draft',
      description: 'second pass',
      priority: taskPriorityUrgent,
      clearDueDate: true,
    );

    final task = await row(id);
    expect(task['title'], 'Final draft');
    expect(task['description'], 'second pass');
    expect(task['priority'], taskPriorityUrgent);
    expect(task['due_date'], isNull);
  });

  test('completing a parent completes its subtasks', () async {
    final parentId = await repository.addTask(title: 'Launch');
    final first = await repository.addSubtask(
      await row(parentId),
      title: 'Docs',
    );
    final second = await repository.addSubtask(
      await row(parentId),
      title: 'Tests',
    );

    await repository.setCompleted(parentId, true);

    expect((await row(parentId))['is_done'], 1);
    expect((await row(first))['is_done'], 1);
    expect((await row(second))['is_done'], 1);
    expect((await row(first))['completed_at'], isNotNull);
  });

  test('parent stays open until every subtask is complete', () async {
    final parentId = await repository.addTask(title: 'Release');
    final first = await repository.addSubtask(
      await row(parentId),
      title: 'Tag build',
    );
    final second = await repository.addSubtask(
      await row(parentId),
      title: 'Announce',
    );

    await repository.setCompleted(first, true);
    expect((await row(parentId))['is_done'], 0);

    await repository.setCompleted(second, true);
    expect((await row(parentId))['is_done'], 1);

    // Re-opening one subtask re-opens the parent.
    await repository.setCompleted(second, false);
    expect((await row(parentId))['is_done'], 0);
  });

  test('deleteTask removes subtasks and re-evaluates the parent', () async {
    final parentId = await repository.addTask(title: 'Trip');
    final doneChild = await repository.addSubtask(
      await row(parentId),
      title: 'Book hotel',
    );
    final openChild = await repository.addSubtask(
      await row(parentId),
      title: 'Pack',
    );
    await repository.setCompleted(doneChild, true);

    await repository.deleteTask(openChild);

    expect(
      await db.query(
        'productivity_tasks',
        where: 'id = ?',
        whereArgs: [openChild],
      ),
      isEmpty,
    );
    expect((await row(parentId))['is_done'], 1);
    expect(await db.query('productivity_tasks'), hasLength(2));

    await repository.deleteTask(parentId);
    expect(await db.query('productivity_tasks'), hasLength(1));
    expect((await row(doneChild))['parent_id'], parentId);
  });

  test('listTasks filters by workspace', () async {
    await repository.addTask(title: 'Personal one', workspaceId: 'ws-a');
    await repository.addTask(title: 'Work one', workspaceId: 'ws-b');

    final scoped = await repository.listTasks(workspaceId: 'ws-a');
    expect(scoped.map((task) => task['title']), ['Personal one']);
    expect(await repository.listTasks(), hasLength(2));
  });
}
