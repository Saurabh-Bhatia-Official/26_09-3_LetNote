import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../data/datasources/database_helper.dart';
import '../../../data/repositories/task_repository.dart';
import '../../providers/notes_provider.dart';
import 'database_manager_screen.dart';

enum _ProductivitySection { tasks, habits, goals, focus, calendar, planner }

class ProductivityScreen extends ConsumerStatefulWidget {
  const ProductivityScreen({super.key});

  @override
  ConsumerState<ProductivityScreen> createState() => _ProductivityScreenState();
}

class _ProductivityScreenState extends ConsumerState<ProductivityScreen> {
  final _uuid = const Uuid();
  _ProductivitySection _section = _ProductivitySection.tasks;
  List<Map<String, Object?>> _tasks = [];
  List<Map<String, Object?>> _habits = [];
  List<Map<String, Object?>> _goals = [];
  List<Map<String, Object?>> _sessions = [];
  List<Map<String, Object?>> _events = [];
  List<Map<String, Object?>> _plans = [];
  bool _loading = true;
  Timer? _timer;
  int _remaining = 25 * 60;
  bool _running = false;
  bool _isBreak = false;
  DateTime _selectedCalendarDate = DateTime.now();
  DateTime _selectedPlannerDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<Database> get _db async => DatabaseHelper.instance.database;

  late final TaskRepository _tasksRepo = TaskRepository(_db);

  Future<void> _load() async {
    final db = await _db;
    final workspaceId = ref.read(noteFilterProvider).workspaceId;
    final tasks = await _tasksRepo.listTasks(workspaceId: workspaceId);
    final habits = await db.query(
      'habits',
      where: 'archived = 0',
      orderBy: 'created_at DESC',
    );
    final goals = await db.query(
      'productivity_goals',
      orderBy: 'created_at DESC',
    );
    final sessions = await db.query(
      'focus_sessions',
      where: workspaceId == null ? null : 'workspace_id = ?',
      whereArgs: workspaceId == null ? null : [workspaceId],
      orderBy: 'started_at DESC',
      limit: 30,
    );
    final events = await db.query('calendar_events', orderBy: 'starts_at ASC');
    final todayKey = _dayKey(_selectedPlannerDate);
    final plans = await db.query(
      'daily_plans',
      where: 'day = ?',
      whereArgs: [todayKey],
      orderBy: 'sort_order ASC',
    );
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _habits = habits;
      _goals = goals;
      _sessions = sessions;
      _events = events;
      _plans = plans;
      _loading = false;
    });
  }

  Future<void> _addTask() async {
    final title = await _askText('New task', 'Task title');
    if (title == null || title.trim().isEmpty) return;
    await _tasksRepo.addTask(
      title: title,
      workspaceId: ref.read(noteFilterProvider).workspaceId,
    );
    await _load();
  }

  Future<void> _addSubtask(Map<String, Object?> parent) async {
    final title = await _askText('New subtask', 'Subtask title');
    if (title == null || title.trim().isEmpty) return;
    await _tasksRepo.addSubtask(parent, title: title);
    await _load();
  }

  Future<void> _editTask(Map<String, Object?> task) async {
    final updated = await showDialog<_TaskDraft>(
      context: context,
      builder: (_) => _TaskEditorDialog(
        title: const Text('Edit task'),
        initialTitle: '${task['title'] ?? ''}',
        initialDescription: '${task['description'] ?? ''}',
        initialPriority: (task['priority'] as int?) ?? taskPriorityMedium,
        initialDueDate: DateTime.tryParse(
          task['due_date'] as String? ?? '',
        )?.toLocal(),
      ),
    );
    if (updated == null) return;
    await _tasksRepo.updateTask(
      task['id'] as String,
      title: updated.title,
      description: updated.description,
      priority: updated.priority,
      dueDate: updated.dueDate,
      clearDueDate: updated.dueDate == null,
    );
    await _load();
  }

  Future<void> _deleteTask(Map<String, Object?> task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete task'),
        content: Text('Delete "${task['title']}" and its subtasks?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _tasksRepo.deleteTask(task['id'] as String);
    await _load();
  }

  Future<void> _addHabit() async {
    final title = await _askText('New habit', 'Habit name');
    if (title == null || title.trim().isEmpty) return;
    await (await _db).insert('habits', {
      'id': _uuid.v4(),
      'title': title.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
    await _load();
  }

  Future<void> _addGoal() async {
    final title = await _askText('New goal', 'Goal title');
    if (title == null || title.trim().isEmpty) return;
    final now = DateTime.now();
    await (await _db).insert('productivity_goals', {
      'id': _uuid.v4(),
      'title': title.trim(),
      'created_at': now.toIso8601String(),
      'progress': 0,
    });
    await _load();
  }

  Future<void> _addCalendarEvent() async {
    final title = await _askText('New calendar event', 'Event title');
    if (title == null || title.trim().isEmpty) return;
    if (!mounted) return;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? 9,
      time?.minute ?? 0,
    );
    final stamp = start.toIso8601String();
    await (await _db).insert('calendar_events', {
      'id': _uuid.v4(),
      'title': title.trim(),
      'description': '',
      'starts_at': stamp,
      'all_day': 0,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    await _load();
  }

  Future<void> _addPlanBlock() async {
    final title = await _askText(
      'Add daily focus block',
      'What will you work on?',
    );
    if (title == null || title.trim().isEmpty) return;
    if (!mounted) return;
    final now = DateTime.now();
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    final selectedDay = _selectedPlannerDate;
    final day = _dayKey(selectedDay);
    final start = DateTime(
      selectedDay.year,
      selectedDay.month,
      selectedDay.day,
      time?.hour ?? 9,
      time?.minute ?? 0,
    );
    final db = await _db;
    final nextOrder =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COALESCE(MAX(sort_order), -1) + 1 FROM daily_plans WHERE day = ?',
            [day],
          ),
        ) ??
        0;
    await db.insert('daily_plans', {
      'id': _uuid.v4(),
      'day': day,
      'title': title.trim(),
      'starts_at': start.toIso8601String(),
      'sort_order': nextOrder,
      'created_at': now.toIso8601String(),
    });
    await _load();
  }

  Future<String?> _askText(String title, String hint) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _toggleTask(Map<String, Object?> task, bool value) async {
    await _tasksRepo.setCompleted(task['id'] as String, value);
    await _load();
  }

  Future<void> _toggleHabit(Map<String, Object?> habit) async {
    final today = DateTime.now();
    final day =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final db = await _db;
    final existing = await db.query(
      'habit_logs',
      where: 'habit_id = ? AND day = ?',
      whereArgs: [habit['id'], day],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert('habit_logs', {
        'id': _uuid.v4(),
        'habit_id': habit['id'],
        'day': day,
        'completed': 1,
      });
    } else {
      await db.delete(
        'habit_logs',
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    }
    await _load();
  }

  Future<Map<String, Object>> _habitSummary(String id) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rows = await (await _db).query(
      'habit_logs',
      columns: ['day'],
      where: 'habit_id = ? AND completed = 1',
      whereArgs: [id],
      orderBy: 'day DESC',
      limit: 370,
    );
    final completedDays = rows.map((row) => row['day'] as String).toSet();
    final todayKey = _dayKey(today);
    final doneToday = completedDays.contains(todayKey);
    var cursor = doneToday ? today : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (completedDays.contains(_dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return {'doneToday': doneToday, 'streak': streak};
  }

  String _dayKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  Future<void> _showHabitCalendar(Map<String, Object?> habit) async {
    var month = DateTime(DateTime.now().year, DateTime.now().month);
    final logsFuture = (await _db).query(
      'habit_logs',
      columns: ['day'],
      where: 'habit_id = ? AND completed = 1',
      whereArgs: [habit['id']],
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('${habit['title']} history'),
          content: SizedBox(
            width: 360,
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: logsFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final complete = snapshot.data!
                    .map((row) => row['day'] as String)
                    .toSet();
                final first = DateTime(month.year, month.month, 1);
                final gridStart = first.subtract(
                  Duration(days: first.weekday - 1),
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => setDialogState(
                            () => month = DateTime(month.year, month.month - 1),
                          ),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatMonthYear(month),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => setDialogState(
                            () => month = DateTime(month.year, month.month + 1),
                          ),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    Row(
                      children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                          .map(
                            (day) => Expanded(child: Center(child: Text(day))),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 250,
                      child: GridView.builder(
                        itemCount: 42,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                            ),
                        itemBuilder: (context, index) {
                          final day = gridStart.add(Duration(days: index));
                          final isComplete = complete.contains(_dayKey(day));
                          return Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isComplete
                                    ? Colors.green.withValues(alpha: .18)
                                    : null,
                                shape: BoxShape.circle,
                                border: DateUtils.isSameDay(day, DateTime.now())
                                    ? Border.all(color: themeColor(context))
                                    : null,
                              ),
                              child: Text(
                                '${day.day}',
                                style: TextStyle(
                                  color: day.month == month.month
                                      ? null
                                      : Theme.of(context).disabledColor,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Icon(Icons.circle, size: 12, color: Colors.green),
                        SizedBox(width: 6),
                        Text('Completed'),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Color themeColor(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  void _startFocus() {
    if (_running) return;
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_remaining <= 1) {
        timer.cancel();
        final duration = _isBreak ? 5 : 25;
        final sessionType = _isBreak ? 'break' : 'focus';
        final started = DateTime.now().subtract(Duration(minutes: duration));
        await (await _db).insert('focus_sessions', {
          'id': _uuid.v4(),
          'started_at': started.toIso8601String(),
          'duration_minutes': duration,
          'session_type': sessionType,
          'completed': 1,
          'workspace_id': ref.read(noteFilterProvider).workspaceId,
        });
        if (!mounted) return;
        setState(() {
          _isBreak = !_isBreak;
          _remaining = (_isBreak ? 5 : 25) * 60;
          _running = false;
        });
        await _load();
      } else if (mounted) {
        setState(() => _remaining--);
      }
    });
  }

  void _resetFocus() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _isBreak = false;
      _remaining = 25 * 60;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      noteFilterProvider.select((filter) => filter.workspaceId),
      (previous, next) {
        if (previous != next) _load();
      },
    );
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Productivity'),
        actions: [
          IconButton(
            tooltip: 'Personal databases',
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DatabaseManagerScreen(),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(12),
                  child: SegmentedButton<_ProductivitySection>(
                    segments: const [
                      ButtonSegment(
                        value: _ProductivitySection.tasks,
                        label: Text('Tasks'),
                        icon: Icon(Icons.task_alt),
                      ),
                      ButtonSegment(
                        value: _ProductivitySection.habits,
                        label: Text('Habits'),
                        icon: Icon(Icons.repeat),
                      ),
                      ButtonSegment(
                        value: _ProductivitySection.goals,
                        label: Text('Goals'),
                        icon: Icon(Icons.flag_outlined),
                      ),
                      ButtonSegment(
                        value: _ProductivitySection.focus,
                        label: Text('Focus'),
                        icon: Icon(Icons.timer_outlined),
                      ),
                      ButtonSegment(
                        value: _ProductivitySection.calendar,
                        label: Text('Calendar'),
                        icon: Icon(Icons.calendar_month),
                      ),
                      ButtonSegment(
                        value: _ProductivitySection.planner,
                        label: Text('Planner'),
                        icon: Icon(Icons.view_timeline_outlined),
                      ),
                    ],
                    selected: {_section},
                    onSelectionChanged: (v) =>
                        setState(() => _section = v.first),
                  ),
                ),
                Expanded(child: _buildSection(theme)),
              ],
            ),
      floatingActionButton:
          _section == _ProductivitySection.tasks ||
              _section == _ProductivitySection.habits ||
              _section == _ProductivitySection.goals ||
              _section == _ProductivitySection.calendar ||
              _section == _ProductivitySection.planner
          ? FloatingActionButton(
              onPressed: _section == _ProductivitySection.tasks
                  ? _addTask
                  : _section == _ProductivitySection.habits
                  ? _addHabit
                  : _section == _ProductivitySection.goals
                  ? _addGoal
                  : _section == _ProductivitySection.calendar
                  ? _addCalendarEvent
                  : _addPlanBlock,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildSection(ThemeData theme) {
    switch (_section) {
      case _ProductivitySection.tasks:
        final pending = _tasks.where((e) => e['is_done'] == 0).length;
        final rootTasks = _tasks.where((task) => task['parent_id'] == null);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '$pending tasks remaining',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (_tasks.isEmpty) const _EmptyState(text: 'Add your first task.'),
            ...rootTasks.map((task) {
              final children = _tasks
                  .where((child) => child['parent_id'] == task['id'])
                  .toList();
              final doneCount = children
                  .where((child) => child['is_done'] == 1)
                  .length;
              return Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    CheckboxListTile(
                      value: task['is_done'] == 1,
                      onChanged: (v) => _toggleTask(task, v ?? false),
                      title: Text(
                        '${task['title']}',
                        style: TextStyle(
                          decoration: task['is_done'] == 1
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task['due_date'] == null
                                ? 'No due date'
                                : 'Due ${DateTime.parse(task['due_date'] as String).toLocal().toString().split(' ').first}',
                          ),
                          if (children.isNotEmpty)
                            Text(
                              '$doneCount of ${children.length} subtasks complete',
                            ),
                        ],
                      ),
                      secondary: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Tooltip(
                            message:
                                '${taskPriorityLabel((task['priority'] as int?) ?? taskPriorityMedium)} priority',
                            child: Icon(
                              _priorityIcon(
                                (task['priority'] as int?) ??
                                    taskPriorityMedium,
                              ),
                              color: _priorityColor(
                                theme,
                                (task['priority'] as int?) ??
                                    taskPriorityMedium,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Task actions',
                            onSelected: (action) {
                              if (action == 'edit') _editTask(task);
                              if (action == 'delete') _deleteTask(task);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: ListTile(
                                  leading: Icon(Icons.edit_outlined),
                                  title: Text('Edit'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: ListTile(
                                  leading: Icon(Icons.delete_outline),
                                  title: Text('Delete'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (children.isNotEmpty)
                      ...children.map(
                        (child) => Padding(
                          padding: const EdgeInsets.only(left: 28),
                          child: CheckboxListTile(
                            dense: true,
                            value: child['is_done'] == 1,
                            onChanged: (v) => _toggleTask(child, v ?? false),
                            title: Text(
                              '${child['title']}',
                              style: TextStyle(
                                decoration: child['is_done'] == 1
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            secondary: PopupMenuButton<String>(
                              tooltip: 'Subtask actions',
                              onSelected: (action) {
                                if (action == 'edit') _editTask(child);
                                if (action == 'delete') _deleteTask(child);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: ListTile(
                                    leading: Icon(Icons.edit_outlined),
                                    title: Text('Edit'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete_outline),
                                    title: Text('Delete'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _addSubtask(task),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add subtask'),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        );
      case _ProductivitySection.habits:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Build a consistent routine',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (_habits.isEmpty)
              const _EmptyState(
                text: 'Add a habit to start tracking daily progress.',
              ),
            ..._habits.map(
              (habit) => FutureBuilder<Map<String, Object>>(
                future: _habitSummary(habit['id'] as String),
                builder: (context, snap) => Card(
                  child: ListTile(
                    leading: Icon(
                      snap.data?['doneToday'] == true
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      color: snap.data?['doneToday'] == true
                          ? Colors.green
                          : theme.colorScheme.primary,
                    ),
                    title: Text('${habit['title']}'),
                    subtitle: Text(
                      snap.hasData
                          ? 'Today · ${snap.data!['streak']} day streak'
                          : 'Loading streak…',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Habit calendar',
                          onPressed: () => _showHabitCalendar(habit),
                          icon: const Icon(Icons.calendar_month_outlined),
                        ),
                        FilledButton.tonal(
                          onPressed: () => _toggleHabit(habit),
                          child: Text(
                            snap.data?['doneToday'] == true ? 'Undo' : 'Done',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      case _ProductivitySection.goals:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Your goals', style: theme.textTheme.titleMedium),
            if (_goals.isEmpty)
              const _EmptyState(
                text: 'Create a personal or professional goal.',
              ),
            ..._goals.map(
              (goal) => Card(
                child: ListTile(
                  title: Text('${goal['title']}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: ((goal['progress'] as num?)?.toDouble() ?? 0)
                            .clamp(0, 1)
                            .toDouble(),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(((goal['progress'] as num?)?.toDouble() ?? 0) * 100).round()}% complete',
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton<int>(
                    onSelected: (v) async {
                      await (await _db).update(
                        'productivity_goals',
                        {'progress': v / 100},
                        where: 'id = ?',
                        whereArgs: [goal['id']],
                      );
                      await _load();
                    },
                    itemBuilder: (_) => [0, 25, 50, 75, 100]
                        .map((v) => PopupMenuItem(value: v, child: Text('$v%')))
                        .toList(),
                  ),
                ),
              ),
            ),
          ],
        );
      case _ProductivitySection.focus:
        final mins = (_remaining ~/ 60).toString().padLeft(2, '0');
        final secs = (_remaining % 60).toString().padLeft(2, '0');
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            Center(
              child: Text(
                _isBreak ? 'Break session' : 'Focus session',
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text('$mins:$secs', style: theme.textTheme.displayLarge),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _running ? null : _startFocus,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _resetFocus,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text('Recent focus sessions', style: theme.textTheme.titleMedium),
            ..._sessions.map(
              (s) => ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text(
                  '${s['duration_minutes']} minute ${s['session_type']}',
                ),
                subtitle: Text('${s['started_at']}'),
              ),
            ),
          ],
        );
      case _ProductivitySection.calendar:
        return _buildCalendar(theme);
      case _ProductivitySection.planner:
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous day',
                    onPressed: () => _selectPlannerDate(
                      _selectedPlannerDate.subtract(const Duration(days: 1)),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(_selectedPlannerDate),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _selectPlannerDate(DateTime.now()),
                    child: const Text('Today'),
                  ),
                  IconButton(
                    tooltip: 'Next day',
                    onPressed: () => _selectPlannerDate(
                      _selectedPlannerDate.add(const Duration(days: 1)),
                    ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _plans.isEmpty
                  ? const _EmptyState(text: 'Add time blocks to plan this day.')
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _plans.length,
                      onReorderItem: _reorderPlan,
                      itemBuilder: (context, index) {
                        final plan = _plans[index];
                        return Card(
                          key: ValueKey(plan['id']),
                          child: ListTile(
                            leading: const Icon(Icons.drag_indicator),
                            title: Text('${plan['title']}'),
                            subtitle: Text(
                              plan['starts_at'] == null
                                  ? 'Unscheduled'
                                  : TimeOfDay.fromDateTime(
                                      DateTime.parse(
                                        plan['starts_at'] as String,
                                      ).toLocal(),
                                    ).format(context),
                            ),
                            trailing: IconButton(
                              tooltip: 'Delete time block',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await (await _db).delete(
                                  'daily_plans',
                                  where: 'id = ?',
                                  whereArgs: [plan['id']],
                                );
                                await _load();
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
    }
  }

  Widget _buildCalendar(ThemeData theme) {
    final monthStart = DateTime(
      _selectedCalendarDate.year,
      _selectedCalendarDate.month,
    );
    final gridStart = monthStart.subtract(
      Duration(days: monthStart.weekday - 1),
    );
    final selectedEvents = _events.where((event) {
      final startsAt = DateTime.tryParse(event['starts_at'] as String? ?? '');
      return startsAt != null &&
          DateUtils.isSameDay(startsAt.toLocal(), _selectedCalendarDate);
    }).toList();
    final selectedTasks = _tasks.where((task) {
      final due = DateTime.tryParse(task['due_date'] as String? ?? '');
      return due != null &&
          DateUtils.isSameDay(due.toLocal(), _selectedCalendarDate);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => setState(
                () => _selectedCalendarDate = DateTime(
                  monthStart.year,
                  monthStart.month - 1,
                  1,
                ),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(monthStart),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            TextButton(
              onPressed: () =>
                  setState(() => _selectedCalendarDate = DateTime.now()),
              child: const Text('Today'),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => setState(
                () => _selectedCalendarDate = DateTime(
                  monthStart.year,
                  monthStart.month + 1,
                  1,
                ),
              ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            'M',
            'T',
            'W',
            'T',
            'F',
            'S',
            'S',
          ].map((day) => Expanded(child: Center(child: Text(day)))).toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 42,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 1.15,
          ),
          itemBuilder: (context, index) {
            final date = gridStart.add(Duration(days: index));
            final hasEvent = _events.any((event) {
              final parsed = DateTime.tryParse(
                event['starts_at'] as String? ?? '',
              );
              return parsed != null &&
                  DateUtils.isSameDay(parsed.toLocal(), date);
            });
            final hasTask = _tasks.any((task) {
              final parsed = DateTime.tryParse(
                task['due_date'] as String? ?? '',
              );
              return parsed != null &&
                  DateUtils.isSameDay(parsed.toLocal(), date);
            });
            final selected = DateUtils.isSameDay(date, _selectedCalendarDate);
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selectedCalendarDate = date),
              child: Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: selected ? theme.colorScheme.primaryContainer : null,
                  borderRadius: BorderRadius.circular(12),
                  border: DateUtils.isSameDay(date, DateTime.now())
                      ? Border.all(color: theme.colorScheme.primary)
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        color: date.month == monthStart.month
                            ? null
                            : theme.disabledColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (hasEvent) _calendarDot(theme.colorScheme.primary),
                        if (hasEvent && hasTask) const SizedBox(width: 3),
                        if (hasTask) _calendarDot(Colors.orange),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          MaterialLocalizations.of(
            context,
          ).formatMediumDate(_selectedCalendarDate),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (selectedEvents.isEmpty && selectedTasks.isEmpty)
          const _EmptyState(text: 'No tasks or events on this day.'),
        ...selectedEvents.map(
          (event) => Card(
            child: ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text('${event['title']}'),
              subtitle: Text(
                TimeOfDay.fromDateTime(
                  DateTime.parse(event['starts_at'] as String).toLocal(),
                ).format(context),
              ),
              trailing: IconButton(
                tooltip: 'Delete event',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await (await _db).delete(
                    'calendar_events',
                    where: 'id = ?',
                    whereArgs: [event['id']],
                  );
                  await _load();
                },
              ),
            ),
          ),
        ),
        ...selectedTasks.map(
          (task) => Card(
            child: CheckboxListTile(
              value: task['is_done'] == 1,
              onChanged: (value) => _toggleTask(task, value ?? false),
              title: Text('${task['title']}'),
              secondary: const Icon(Icons.task_alt_outlined),
            ),
          ),
        ),
      ],
    );
  }

  Widget _calendarDot(Color color) => Container(
    width: 5,
    height: 5,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  Future<void> _selectPlannerDate(DateTime date) async {
    setState(
      () => _selectedPlannerDate = DateTime(date.year, date.month, date.day),
    );
    await _load();
  }

  Future<void> _reorderPlan(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= _plans.length ||
        newIndex < 0 ||
        newIndex >= _plans.length) {
      return;
    }
    final reordered = [..._plans];
    final plan = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, plan);
    setState(() => _plans = reordered);
    final db = await _db;
    final batch = db.batch();
    for (var index = 0; index < reordered.length; index++) {
      batch.update(
        'daily_plans',
        {'sort_order': index},
        where: 'id = ?',
        whereArgs: [reordered[index]['id']],
      );
    }
    await batch.commit(noResult: true);
  }

  IconData _priorityIcon(int priority) {
    switch (priority) {
      case taskPriorityUrgent:
        return Icons.local_fire_department;
      case taskPriorityHigh:
        return Icons.priority_high;
      case taskPriorityLow:
        return Icons.low_priority;
      default:
        return Icons.flag_outlined;
    }
  }

  Color? _priorityColor(ThemeData theme, int priority) {
    switch (priority) {
      case taskPriorityUrgent:
        return theme.colorScheme.error;
      case taskPriorityHigh:
        return Colors.orange;
      case taskPriorityLow:
        return theme.disabledColor;
      default:
        return null;
    }
  }
}

/// Result of the edit dialog; a null [dueDate] means "no due date".
class _TaskDraft {
  const _TaskDraft({
    required this.title,
    required this.description,
    required this.priority,
    required this.dueDate,
  });

  final String title;
  final String description;
  final int priority;
  final DateTime? dueDate;
}

class _TaskEditorDialog extends StatefulWidget {
  const _TaskEditorDialog({
    required this.title,
    required this.initialTitle,
    required this.initialDescription,
    required this.initialPriority,
    required this.initialDueDate,
  });

  final Widget title;
  final String initialTitle;
  final String initialDescription;
  final int initialPriority;
  final DateTime? initialDueDate;

  @override
  State<_TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<_TaskEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late int _priority;
  late DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _descriptionController = TextEditingController(
      text: widget.initialDescription,
    );
    _priority = widget.initialPriority;
    _dueDate = widget.initialDueDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  void _submit() {
    if (_titleController.text.trim().isEmpty) return;
    Navigator.pop(
      context,
      _TaskDraft(
        title: _titleController.text,
        description: _descriptionController.text,
        priority: _priority,
        dueDate: _dueDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: widget.title,
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descriptionController,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              Text('Priority', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final priority in const [
                    taskPriorityLow,
                    taskPriorityMedium,
                    taskPriorityHigh,
                    taskPriorityUrgent,
                  ])
                    ChoiceChip(
                      label: Text(taskPriorityLabel(priority)),
                      selected: _priority == priority,
                      onSelected: (_) => setState(() => _priority = priority),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _dueDate == null
                          ? 'No due date'
                          : 'Due ${MaterialLocalizations.of(context).formatMediumDate(_dueDate!)}',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickDueDate,
                    icon: const Icon(Icons.event_outlined),
                    label: const Text('Pick date'),
                  ),
                  if (_dueDate != null)
                    IconButton(
                      tooltip: 'Clear due date',
                      onPressed: () => setState(() => _dueDate = null),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String text;
  const _EmptyState({required this.text});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    ),
  );
}
