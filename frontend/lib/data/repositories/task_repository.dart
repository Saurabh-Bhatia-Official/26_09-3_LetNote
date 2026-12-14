import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Priority values persisted in `productivity_tasks.priority`.
const int taskPriorityLow = 0;
const int taskPriorityMedium = 1;
const int taskPriorityHigh = 2;
const int taskPriorityUrgent = 3;

String taskPriorityLabel(int priority) {
  switch (priority) {
    case taskPriorityLow:
      return 'Low';
    case taskPriorityHigh:
      return 'High';
    case taskPriorityUrgent:
      return 'Urgent';
    default:
      return 'Medium';
  }
}

/// Offline CRUD for productivity tasks and subtasks.
///
/// Completion is kept consistent in both directions: completing a parent
/// completes its children, and check operations on a subtask roll up to the
/// parent when every sibling is done. Deleting a parent removes its subtasks so
/// the hierarchy never keeps orphaned children.
class TaskRepository {
  TaskRepository(this._db, {this._uuid = const Uuid()});

  final Future<Database> _db;
  final Uuid _uuid;

  Future<List<Map<String, Object?>>> listTasks({String? workspaceId}) async {
    final db = await _db;
    return db.query(
      'productivity_tasks',
      where: workspaceId == null ? null : 'workspace_id = ?',
      whereArgs: workspaceId == null ? null : [workspaceId],
      orderBy: 'is_done ASC, due_date ASC, created_at DESC',
    );
  }

  Future<String> addTask({
    required String title,
    String description = '',
    DateTime? dueDate,
    int priority = taskPriorityMedium,
    String? workspaceId,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = _uuid.v4();
    await (await _db).insert('productivity_tasks', {
      'id': id,
      'title': title.trim(),
      'description': description,
      'due_date': dueDate?.toIso8601String(),
      'priority': priority,
      'is_done': 0,
      'workspace_id': workspaceId,
      'created_at': now,
      'updated_at': now,
    });
    return id;
  }

  Future<String> addSubtask(
    Map<String, Object?> parent, {
    required String title,
    bool inheritDueDate = true,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = _uuid.v4();
    await (await _db).insert('productivity_tasks', {
      'id': id,
      'title': title.trim(),
      'description': '',
      'due_date': inheritDueDate ? parent['due_date'] : null,
      'priority': parent['priority'] ?? taskPriorityMedium,
      'is_done': 0,
      'parent_id': parent['id'],
      'workspace_id': parent['workspace_id'],
      'created_at': now,
      'updated_at': now,
    });
    await _syncParentCompletion(parent['id'] as String);
    return id;
  }

  /// Persists edited fields while preserving the parent/child link.
  /// Passing [clearDueDate] removes the due date.
  Future<void> updateTask(
    String id, {
    String? title,
    String? description,
    DateTime? dueDate,
    bool clearDueDate = false,
    int? priority,
  }) async {
    final changes = <String, Object?>{};
    if (title != null && title.trim().isNotEmpty) {
      changes['title'] = title.trim();
    }
    if (description != null) changes['description'] = description;
    if (priority != null) changes['priority'] = priority;
    if (clearDueDate) {
      changes['due_date'] = null;
    } else if (dueDate != null) {
      changes['due_date'] = dueDate.toIso8601String();
    }
    if (changes.isEmpty) return;
    changes['updated_at'] = DateTime.now().toIso8601String();
    await (await _db).update(
      'productivity_tasks',
      changes,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Marks a task complete/incomplete and cascades to children, then rolls
  /// completion up to the parent when the toggled row is a subtask.
  Future<void> setCompleted(String id, bool value) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final rows = await db.query(
      'productivity_tasks',
      columns: ['parent_id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final parentId = rows.first['parent_id'] as String?;

    await db.update(
      'productivity_tasks',
      {
        'is_done': value ? 1 : 0,
        'completed_at': value ? now : null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    if (parentId == null) {
      // Parents drive their children.
      await db.rawUpdate(
        'UPDATE productivity_tasks SET is_done = ?, completed_at = ?, updated_at = ? WHERE parent_id = ?',
        [value ? 1 : 0, value ? now : null, now, id],
      );
    } else {
      await _syncParentCompletion(parentId, timestamp: now);
    }
  }

  /// Deletes a task and its subtasks, then re-evaluates the former parent.
  Future<void> deleteTask(String id) async {
    final db = await _db;
    final rows = await db.query(
      'productivity_tasks',
      columns: ['parent_id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final parentId = rows.isEmpty ? null : rows.first['parent_id'] as String?;
    await db.delete('productivity_tasks', where: 'id = ?', whereArgs: [id]);
    if (parentId != null) await _syncParentCompletion(parentId);
  }

  /// Marks a parent done only when it has subtasks and all of them are done.
  Future<void> _syncParentCompletion(
    String parentId, {
    String? timestamp,
  }) async {
    final db = await _db;
    final now = timestamp ?? DateTime.now().toIso8601String();
    final siblings = await db.query(
      'productivity_tasks',
      columns: ['is_done'],
      where: 'parent_id = ?',
      whereArgs: [parentId],
    );
    final allDone =
        siblings.isNotEmpty && siblings.every((row) => row['is_done'] == 1);
    await db.update(
      'productivity_tasks',
      {
        'is_done': allDone ? 1 : 0,
        'completed_at': allDone ? now : null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [parentId],
    );
  }
}
