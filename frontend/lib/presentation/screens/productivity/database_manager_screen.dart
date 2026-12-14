import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../data/datasources/database_helper.dart';

class DatabaseManagerScreen extends StatefulWidget {
  const DatabaseManagerScreen({super.key});

  @override
  State<DatabaseManagerScreen> createState() => _DatabaseManagerScreenState();
}

class _DatabaseManagerScreenState extends State<DatabaseManagerScreen> {
  final _uuid = const Uuid();
  List<Map<String, Object?>> _databases = [];
  List<Map<String, Object?>> _properties = [];
  List<Map<String, Object?>> _rows = [];
  String? _databaseId;
  String _view = 'table';
  String? _sortProperty;
  bool _ascending = true;
  String _query = '';
  bool _loading = true;

  Future<Database> get _db async => DatabaseHelper.instance.database;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await _db;
    var databases = await db.query(
      'custom_databases',
      orderBy: 'name COLLATE NOCASE',
    );
    // Make the personal database available on a fresh install instead of
    // presenting an empty manager that requires users to discover "New".
    final hasPersonalDatabase = databases.any(
      (database) =>
          (database['name'] as String).trim().toLowerCase() == 'personal',
    );
    if (!hasPersonalDatabase) {
      final id = _uuid.v4();
      await db.transaction((txn) async {
        await txn.insert('custom_databases', {
          'id': id,
          'name': 'Personal',
          'schema_json': '{}',
          'created_at': DateTime.now().toIso8601String(),
        });
        final defaults = [
          ('personal-title', 'Title', 'text'),
          ('personal-content', 'Content', 'text'),
          ('personal-updated', 'Updated', 'date'),
        ];
        for (var index = 0; index < defaults.length; index++) {
          final property = defaults[index];
          await txn.insert('database_properties', {
            'id': property.$1,
            'database_id': id,
            'name': property.$2,
            'property_type': property.$3,
            'options_json': '{}',
            'sort_order': index,
          });
        }
        for (final view in ['table', 'list', 'gallery']) {
          await txn.insert('database_views', {
            'id': 'personal-$view',
            'database_id': id,
            'name': view,
            'view_type': view,
            'config_json': '{}',
            'sort_order': ['table', 'list', 'gallery'].indexOf(view),
          });
        }
      });
      databases = await db.query(
        'custom_databases',
        orderBy: 'name COLLATE NOCASE',
      );
    }
    final selectedId = databases.any((db) => db['id'] == _databaseId)
        ? _databaseId
        : databases
                  .where(
                    (database) =>
                        (database['name'] as String).trim().toLowerCase() ==
                        'personal',
                  )
                  .map((database) => database['id'] as String)
                  .firstOrNull ??
              (databases.isEmpty ? null : databases.first['id'] as String);
    final properties = selectedId == null
        ? <Map<String, Object?>>[]
        : await db.query(
            'database_properties',
            where: 'database_id = ?',
            whereArgs: [selectedId],
            orderBy: 'sort_order',
          );
    final rows = selectedId == null
        ? <Map<String, Object?>>[]
        : await db.query(
            'custom_database_rows',
            where: 'database_id = ?',
            whereArgs: [selectedId],
            orderBy: 'sort_order',
          );
    if (!mounted) return;
    setState(() {
      _databases = databases;
      _databaseId = selectedId;
      _properties = properties;
      _rows = rows;
      _loading = false;
    });
  }

  Future<String?> _textDialog(
    String title,
    String label, {
    String initial = '',
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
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

  Future<void> _createDatabase() async {
    final name = await _textDialog('New database', 'Database name');
    if (name == null || name.trim().isEmpty) return;
    final cleanName = name.trim();
    try {
      final db = await _db;
      final duplicate = await db.query(
        'custom_databases',
        where: 'LOWER(name) = LOWER(?)',
        whereArgs: [cleanName],
        limit: 1,
      );
      if (duplicate.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('A database with that name already exists.')),
          );
        }
        return;
      }
      final id = _uuid.v4();
      final now = DateTime.now().toIso8601String();
      await db.transaction((txn) async {
        await txn.insert('custom_databases', {
          'id': id,
          'name': cleanName,
          'schema_json': '{}',
          'created_at': now,
        });
        const properties = [
          ('title', 'Title', 'text'),
          ('content', 'Content', 'text'),
          ('updated', 'Updated', 'date'),
        ];
        for (var index = 0; index < properties.length; index++) {
          final property = properties[index];
          await txn.insert('database_properties', {
            'id': _uuid.v4(),
            'database_id': id,
            'name': property.$2,
            'property_type': property.$3,
            'options_json': '{}',
            'sort_order': index,
          });
        }
        for (final view in ['table', 'list', 'gallery']) {
          await txn.insert('database_views', {
            'id': _uuid.v4(),
            'database_id': id,
            'name': view,
            'view_type': view,
            'config_json': '{}',
            'sort_order': ['table', 'list', 'gallery'].indexOf(view),
          });
        }
      });
      _databaseId = id;
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create database: $error')),
        );
      }
    }
  }

  Future<void> _addProperty() async {
    final name = await _textDialog('New property', 'Property name');
    if (name == null || name.trim().isEmpty || _databaseId == null) return;
    if (!mounted) return;
    String type = 'text';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Property type · ${name.trim()}'),
          content: DropdownButtonFormField<String>(
            initialValue: type,
            items: const [
              DropdownMenuItem(value: 'text', child: Text('Text')),
              DropdownMenuItem(value: 'number', child: Text('Number')),
              DropdownMenuItem(value: 'date', child: Text('Date')),
              DropdownMenuItem(value: 'checkbox', child: Text('Checkbox')),
            ],
            onChanged: (value) => setDialogState(() => type = value ?? 'text'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add property'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true) return;
    final db = await _db;
    await db.insert('database_properties', {
      'id': _uuid.v4(),
      'database_id': _databaseId,
      'name': name.trim(),
      'property_type': type,
      'options_json': '{}',
      'sort_order': _properties.length,
    });
    await _load();
  }

  Future<void> _editRow({Map<String, Object?>? row}) async {
    if (_databaseId == null) return;
    final existing = row == null
        ? <String, dynamic>{}
        : jsonDecode(row['data_json'] as String) as Map<String, dynamic>;
    final controllers = <String, TextEditingController>{};
    final checks = <String, bool>{};
    for (final property in _properties) {
      final id = property['id'] as String;
      controllers[id] = TextEditingController(text: '${existing[id] ?? ''}');
      checks[id] = existing[id] == true;
    }
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(row == null ? 'New row' : 'Edit row'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _properties.map((property) {
                final id = property['id'] as String;
                final name = property['name'] as String;
                if (property['property_type'] == 'checkbox') {
                  return StatefulBuilder(
                    builder: (ctx, setDialogState) => SwitchListTile(
                      title: Text(name),
                      value: checks[id] ?? false,
                      onChanged: (value) =>
                          setDialogState(() => checks[id] = value),
                    ),
                  );
                }
                if (property['property_type'] == 'date') {
                  return StatefulBuilder(
                    builder: (ctx, setDialogState) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(name),
                      subtitle: Text(
                        controllers[id]!.text.isEmpty
                            ? 'No date'
                            : controllers[id]!.text,
                      ),
                      trailing: IconButton(
                        tooltip: 'Choose date',
                        icon: const Icon(Icons.calendar_month_outlined),
                        onPressed: () async {
                          final selected = await showDatePicker(
                            context: ctx,
                            initialDate:
                                DateTime.tryParse(controllers[id]!.text) ??
                                DateTime.now(),
                            firstDate: DateTime(1970),
                            lastDate: DateTime(2100),
                          );
                          if (selected != null) {
                            setDialogState(
                              () => controllers[id]!.text = selected
                                  .toIso8601String()
                                  .substring(0, 10),
                            );
                          }
                        },
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: controllers[id],
                    keyboardType: property['property_type'] == 'number'
                        ? TextInputType.number
                        : TextInputType.text,
                    decoration: InputDecoration(labelText: name),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == true) {
      final data = <String, Object?>{};
      for (final property in _properties) {
        final id = property['id'] as String;
        final type = property['property_type'];
        data[id] = type == 'checkbox'
            ? (checks[id] ?? false)
            : controllers[id]!.text.trim();
      }
      final db = await _db;
      if (row == null) {
        await db.insert('custom_database_rows', {
          'id': _uuid.v4(),
          'database_id': _databaseId,
          'data_json': jsonEncode(data),
          'sort_order': _rows.length,
          'created_at': DateTime.now().toIso8601String(),
        });
      } else {
        await db.update(
          'custom_database_rows',
          {'data_json': jsonEncode(data)},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
    for (final controller in controllers.values) {
      controller.dispose();
    }
    await _load();
  }

  List<Map<String, Object?>> get _visibleRows {
    final filtered = _rows.where((row) {
      if (_query.trim().isEmpty) return true;
      final data =
          jsonDecode(row['data_json'] as String) as Map<String, dynamic>;
      return _properties.any(
        (property) => '${data[property['id']] ?? ''}'.toLowerCase().contains(
          _query.toLowerCase(),
        ),
      );
    }).toList();
    if (_sortProperty != null) {
      filtered.sort((a, b) {
        final ad = jsonDecode(a['data_json'] as String) as Map<String, dynamic>;
        final bd = jsonDecode(b['data_json'] as String) as Map<String, dynamic>;
        final property = _properties.firstWhere(
          (item) => item['id'] == _sortProperty,
        );
        final order = property['property_type'] == 'number'
            ? (num.tryParse('${ad[_sortProperty] ?? ''}') ?? 0).compareTo(
                num.tryParse('${bd[_sortProperty] ?? ''}') ?? 0,
              )
            : '${ad[_sortProperty] ?? ''}'.compareTo(
                '${bd[_sortProperty] ?? ''}',
              );
        return _ascending ? order : -order;
      });
    }
    return filtered;
  }

  String _cell(Map<String, Object?> row, Map<String, Object?> property) {
    final data = jsonDecode(row['data_json'] as String) as Map<String, dynamic>;
    final value = data[property['id']];
    if (value == true) return 'Yes';
    if (value == false) return 'No';
    return '${value ?? ''}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedDb = _databases
        .where((db) => db['id'] == _databaseId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(selectedDb == null ? 'Databases' : '${selectedDb['name']}'),
        actions: [
          if (_databases.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.storage_outlined),
              onSelected: (id) {
                setState(() => _databaseId = id);
                _load();
              },
              itemBuilder: (context) => _databases
                  .map(
                    (db) => PopupMenuItem(
                      value: db['id'] as String,
                      child: Text('${db['name']}'),
                    ),
                  )
                  .toList(),
            ),
          IconButton(
            tooltip: 'New database',
            onPressed: _createDatabase,
            icon: const Icon(Icons.add_box_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _databaseId == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.table_chart_outlined, size: 48),
                  const SizedBox(height: 12),
                  const Text('Create a database to organize your information.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _createDatabase,
                    icon: const Icon(Icons.add),
                    label: const Text('New database'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'table',
                            label: Text('Table'),
                            icon: Icon(Icons.table_chart_outlined),
                          ),
                          ButtonSegment(
                            value: 'list',
                            label: Text('List'),
                            icon: Icon(Icons.view_list),
                          ),
                          ButtonSegment(
                            value: 'gallery',
                            label: Text('Gallery'),
                            icon: Icon(Icons.grid_view),
                          ),
                        ],
                        selected: {_view},
                        onSelectionChanged: (value) =>
                            setState(() => _view = value.first),
                      ),
                      OutlinedButton.icon(
                        onPressed: _addProperty,
                        icon: const Icon(Icons.view_column_outlined),
                        label: const Text('Property'),
                      ),
                      FilledButton.icon(
                        onPressed: () => _editRow(),
                        icon: const Icon(Icons.add),
                        label: const Text('New row'),
                      ),
                      SizedBox(
                        width: 200,
                        child: TextField(
                          decoration: const InputDecoration(
                            isDense: true,
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Filter rows',
                          ),
                          onChanged: (value) => setState(() => _query = value),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_properties.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Add properties to define your database columns.',
                    ),
                  ),
                Expanded(child: _buildRows(theme)),
              ],
            ),
    );
  }

  Widget _buildRows(ThemeData theme) {
    final rows = _visibleRows;
    if (_view == 'table') {
      return ListView(
        scrollDirection: Axis.horizontal,
        children: [
          SingleChildScrollView(
            child: DataTable(
              sortColumnIndex: _sortProperty == null
                  ? null
                  : _properties.indexWhere(
                      (item) => item['id'] == _sortProperty,
                    ),
              sortAscending: _ascending,
              columns: _properties
                  .map(
                    (property) => DataColumn(
                      label: Text('${property['name']}'),
                      onSort: (_, _) => setState(() {
                        _ascending = _sortProperty == property['id']
                            ? !_ascending
                            : true;
                        _sortProperty = property['id'] as String;
                      }),
                    ),
                  )
                  .toList(),
              rows: rows
                  .map(
                    (row) => DataRow(
                      onSelectChanged: (_) => _editRow(row: row),
                      cells: _properties
                          .map(
                            (property) => DataCell(Text(_cell(row, property))),
                          )
                          .toList(),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      );
    }
    if (_view == 'gallery') {
      return GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 300,
          childAspectRatio: 1.35,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: rows.length,
        itemBuilder: (context, index) => Card(
          child: InkWell(
            onTap: () => _editRow(row: rows[index]),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _properties.isEmpty
                        ? 'Row ${index + 1}'
                        : _cell(rows[index], _properties.first),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  ..._properties
                      .skip(1)
                      .take(4)
                      .map(
                        (property) => Text(
                          '${property['name']}: ${_cell(rows[index], property)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) => ListTile(
        title: Text(
          _properties.isEmpty
              ? 'Row ${index + 1}'
              : _cell(rows[index], _properties.first),
        ),
        subtitle: Text(
          _properties
              .skip(1)
              .map((p) => '${p['name']}: ${_cell(rows[index], p)}')
              .join(' · '),
        ),
        onTap: () => _editRow(row: rows[index]),
      ),
    );
  }
}
