import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    // Enable FFI on Windows, macOS, and Linux
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    // On web, sqflite_common_ffi_web maps this logical database name to
    // browser IndexedDB. On native/desktop, keep the database in app documents.
    late final String dbPath;
    if (kIsWeb) {
      dbPath = 'letnote.db';
    } else {
      final docDir = await getApplicationDocumentsDirectory();
      final dbFolder = Directory(p.join(docDir.path, 'LetNote'));
      if (!await dbFolder.exists()) {
        await dbFolder.create(recursive: true);
      }
      dbPath = p.join(dbFolder.path, 'letnote.db');
    }

    return await openDatabase(
      dbPath,
      version: 6,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: _onConfigure,
      onOpen: (db) async {
        await _ensureLocalAuthSchema(db);
        await _ensureProductivitySchema(db);
        await _ensureExtendedProductivitySchema(db);
        await _ensureCloudSyncSchema(db);
        await _removeLegacySyncSchema(db);
        await _cleanupExpiredTrash(db);
      },
    );
  }

  Future<void> _onConfigure(Database db) async {
    // Enable foreign keys and WAL mode for reliability and performance
    await db.execute('PRAGMA foreign_keys = ON');
    try {
      await db.execute('PRAGMA journal_mode = WAL');
    } catch (_) {
      // Some in-memory or specific environments may not support WAL
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Folders table
    await db.execute('''
      CREATE TABLE folders (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        parent_folder_id TEXT,
        name TEXT NOT NULL,
        is_group INTEGER DEFAULT 0,
        sort_order INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (parent_folder_id) REFERENCES folders(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_folders_parent ON folders(parent_folder_id)',
    );

    // 2. Notes table
    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        folder_id TEXT,
        title TEXT NOT NULL DEFAULT '',
        body_delta TEXT NOT NULL DEFAULT '',
        note_type TEXT NOT NULL DEFAULT 'standard',
        is_pinned INTEGER NOT NULL DEFAULT 0,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_locked INTEGER NOT NULL DEFAULT 0,
        is_important INTEGER NOT NULL DEFAULT 0,
        is_template INTEGER NOT NULL DEFAULT 0,
        encrypted_body TEXT,
        word_count INTEGER NOT NULL DEFAULT 0,
        char_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (folder_id) REFERENCES folders(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_notes_folder ON notes(folder_id)');
    await db.execute('CREATE INDEX idx_notes_deleted ON notes(deleted_at)');
    await db.execute('CREATE INDEX idx_notes_pinned ON notes(is_pinned)');
    await db.execute('CREATE INDEX idx_notes_favorite ON notes(is_favorite)');
    await db.execute('CREATE INDEX idx_notes_archived ON notes(is_archived)');

    // 3. Tags table
    await db.execute('''
      CREATE TABLE tags (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        name TEXT NOT NULL UNIQUE,
        color_hex TEXT
      )
    ''');

    // 4. Note Tags junction table
    await db.execute('''
      CREATE TABLE note_tags (
        note_id TEXT NOT NULL,
        tag_id TEXT NOT NULL,
        PRIMARY KEY (note_id, tag_id),
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE,
        FOREIGN KEY (tag_id) REFERENCES tags(id) ON DELETE CASCADE
      )
    ''');

    // 5. Attachments table
    await db.execute('''
      CREATE TABLE attachments (
        id TEXT PRIMARY KEY,
        note_id TEXT NOT NULL,
        file_name TEXT NOT NULL,
        file_path TEXT NOT NULL,
        mime_type TEXT NOT NULL,
        size_bytes INTEGER NOT NULL,
        ocr_text TEXT,
        is_encrypted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_attachments_note ON attachments(note_id)',
    );

    // 6. Checklist Items table
    await db.execute('''
      CREATE TABLE checklist_items (
        id TEXT PRIMARY KEY,
        note_id TEXT NOT NULL,
        content TEXT NOT NULL,
        is_checked INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_checklists_note ON checklist_items(note_id)',
    );

    // 7. Note Versions table
    await db.execute('''
      CREATE TABLE note_versions (
        id TEXT PRIMARY KEY,
        note_id TEXT NOT NULL,
        title_snapshot TEXT NOT NULL,
        body_delta_snapshot TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_versions_note ON note_versions(note_id, created_at)',
    );

    // 8. Settings table
    await db.execute('''
      CREATE TABLE settings (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        key TEXT NOT NULL UNIQUE,
        value TEXT NOT NULL
      )
    ''');

    await _ensureLocalAuthSchema(db);
    await _ensureProductivitySchema(db);

    // 10. SQLite FTS5 virtual table for lightning-fast full text search (<150ms over 10k notes)
    try {
      await db.execute('''
        CREATE VIRTUAL TABLE notes_fts USING fts5(
          note_id UNINDEXED,
          title,
          plain_text_body,
          tag_names,
          ocr_text,
          tokenize='unicode61'
        )
      ''');
    } catch (e) {
      // In case FTS5 isn't available on a specific platform fallback to standard virtual table
      debugPrint('FTS5 initialization notice: $e');
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute(
          'ALTER TABLE folders ADD COLUMN is_group INTEGER DEFAULT 0',
        );
      } catch (_) {}
    }
    if (oldVersion < 3) {
      await _ensureLocalAuthSchema(db);
    }
    if (oldVersion < 4) {
      await _removeLegacySyncSchema(db);
    }
    if (oldVersion < 5) {
      await _ensureProductivitySchema(db);
    }
    if (oldVersion < 6) {
      await _ensureExtendedProductivitySchema(db);
    }
  }

  /// Additive offline productivity tables. Existing note data is never rewritten.
  Future<void> _ensureProductivitySchema(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS workspaces (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'personal',
      color INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL
    )''');
    final existingWorkspaces = await db.query(
      'workspaces',
      columns: ['id'],
      limit: 1,
    );
    if (existingWorkspaces.isEmpty) {
      final now = DateTime.now().toIso8601String();
      for (final workspace in const [
        ['workspace-personal', 'Personal', 'personal'],
        ['workspace-study', 'Study', 'study'],
        ['workspace-work', 'Work', 'work'],
      ]) {
        await db.insert('workspaces', {
          'id': workspace[0],
          'name': workspace[1],
          'kind': workspace[2],
          'created_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    await db.execute('''CREATE TABLE IF NOT EXISTS productivity_tasks (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
      due_date TEXT, priority INTEGER NOT NULL DEFAULT 1, is_done INTEGER NOT NULL DEFAULT 0,
      parent_id TEXT, workspace_id TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
      FOREIGN KEY(parent_id) REFERENCES productivity_tasks(id) ON DELETE CASCADE,
      FOREIGN KEY(workspace_id) REFERENCES workspaces(id) ON DELETE SET NULL
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_productivity_tasks_due ON productivity_tasks(due_date, is_done)',
    );
    await db.execute('''CREATE TABLE IF NOT EXISTS habits (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, color INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL, archived INTEGER NOT NULL DEFAULT 0
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS habit_logs (
      id TEXT PRIMARY KEY, habit_id TEXT NOT NULL, day TEXT NOT NULL, completed INTEGER NOT NULL DEFAULT 1,
      UNIQUE(habit_id, day), FOREIGN KEY(habit_id) REFERENCES habits(id) ON DELETE CASCADE
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS productivity_goals (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
      target_date TEXT, progress REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS focus_sessions (
      id TEXT PRIMARY KEY, started_at TEXT NOT NULL, duration_minutes INTEGER NOT NULL,
      session_type TEXT NOT NULL DEFAULT 'focus', completed INTEGER NOT NULL DEFAULT 1
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS custom_databases (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, schema_json TEXT NOT NULL DEFAULT '{}',
      created_at TEXT NOT NULL
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS custom_database_rows (
      id TEXT PRIMARY KEY, database_id TEXT NOT NULL, data_json TEXT NOT NULL DEFAULT '{}',
      sort_order INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL,
      FOREIGN KEY(database_id) REFERENCES custom_databases(id) ON DELETE CASCADE
    )''');
  }

  /// Additive schema for workspace hierarchy, calendar, daily planning,
  /// page blocks and configurable database views. Existing rows are retained.
  Future<void> _ensureExtendedProductivitySchema(Database db) async {
    Future<void> addColumn(
      String table,
      String column,
      String definition,
    ) async {
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      if (!columns.any((row) => row['name'] == column)) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
      }
    }

    await addColumn('notes', 'workspace_id', 'TEXT');
    await addColumn('notes', 'parent_note_id', 'TEXT');
    await addColumn('notes', 'sort_order', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('notes', 'cover_path', 'TEXT');
    await addColumn('productivity_tasks', 'completed_at', 'TEXT');
    await addColumn('productivity_tasks', 'estimated_minutes', 'INTEGER');
    await addColumn('focus_sessions', 'workspace_id', 'TEXT');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_workspace ON notes(workspace_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_parent ON notes(parent_note_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_order ON notes(sort_order)',
    );

    await db.execute('''CREATE TABLE IF NOT EXISTS calendar_events (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
      starts_at TEXT NOT NULL, ends_at TEXT, all_day INTEGER NOT NULL DEFAULT 0,
      color INTEGER NOT NULL DEFAULT 0, linked_task_id TEXT, workspace_id TEXT,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_calendar_events_start ON calendar_events(starts_at)',
    );
    await db.execute('''CREATE TABLE IF NOT EXISTS daily_plans (
      id TEXT PRIMARY KEY, day TEXT NOT NULL, title TEXT NOT NULL,
      starts_at TEXT, ends_at TEXT, task_id TEXT, notes TEXT NOT NULL DEFAULT '',
      sort_order INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL,
      UNIQUE(day, sort_order)
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_daily_plans_day ON daily_plans(day, sort_order)',
    );
    await db.execute('''CREATE TABLE IF NOT EXISTS page_blocks (
      id TEXT PRIMARY KEY, note_id TEXT NOT NULL, parent_block_id TEXT,
      block_type TEXT NOT NULL DEFAULT 'paragraph', content TEXT NOT NULL DEFAULT '',
      properties_json TEXT NOT NULL DEFAULT '{}', sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
      FOREIGN KEY(note_id) REFERENCES notes(id) ON DELETE CASCADE,
      FOREIGN KEY(parent_block_id) REFERENCES page_blocks(id) ON DELETE CASCADE
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_page_blocks_note_order ON page_blocks(note_id, sort_order)',
    );
    await db.execute('''CREATE TABLE IF NOT EXISTS database_properties (
      id TEXT PRIMARY KEY, database_id TEXT NOT NULL, name TEXT NOT NULL,
      property_type TEXT NOT NULL DEFAULT 'text', options_json TEXT NOT NULL DEFAULT '{}',
      sort_order INTEGER NOT NULL DEFAULT 0,
      FOREIGN KEY(database_id) REFERENCES custom_databases(id) ON DELETE CASCADE
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_database_properties_parent ON database_properties(database_id, sort_order)',
    );
    await db.execute('''CREATE TABLE IF NOT EXISTS database_views (
      id TEXT PRIMARY KEY, database_id TEXT NOT NULL, name TEXT NOT NULL,
      view_type TEXT NOT NULL DEFAULT 'table', config_json TEXT NOT NULL DEFAULT '{}',
      sort_order INTEGER NOT NULL DEFAULT 0,
      FOREIGN KEY(database_id) REFERENCES custom_databases(id) ON DELETE CASCADE
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS page_activity (
      id TEXT PRIMARY KEY, note_id TEXT NOT NULL, action TEXT NOT NULL,
      occurred_at TEXT NOT NULL, metadata_json TEXT NOT NULL DEFAULT '{}',
      FOREIGN KEY(note_id) REFERENCES notes(id) ON DELETE CASCADE
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_page_activity_time ON page_activity(occurred_at DESC)',
    );
    await db.execute('''CREATE TABLE IF NOT EXISTS page_favorites (
      note_id TEXT PRIMARY KEY, created_at TEXT NOT NULL,
      FOREIGN KEY(note_id) REFERENCES notes(id) ON DELETE CASCADE
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS trash_cleanup_log (
      id TEXT PRIMARY KEY, cleaned_at TEXT NOT NULL, deleted_count INTEGER NOT NULL DEFAULT 0
    )''');
  }

  /// Permanently removes notes that have remained in Trash for 30 days.
  /// Attachment files are removed only when their metadata belongs to an
  /// expired trashed note. All other note and attachment data is untouched.
  Future<void> _cleanupExpiredTrash(Database db) async {
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .toIso8601String();
    final expired = await db.query(
      'notes',
      columns: ['id'],
      where: 'deleted_at IS NOT NULL AND deleted_at < ?',
      whereArgs: [cutoff],
    );
    if (expired.isEmpty) return;
    final ids = expired.map((row) => row['id'] as String).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final attachments = await db.query(
      'attachments',
      columns: ['file_path'],
      where: 'note_id IN ($placeholders)',
      whereArgs: ids,
    );
    for (final attachment in attachments) {
      final filePath = attachment['file_path'] as String?;
      if (filePath == null || filePath.isEmpty) continue;
      try {
        final file = File(filePath);
        if (await file.exists()) await file.delete();
      } catch (error) {
        debugPrint('LetNote trash attachment cleanup skipped: $error');
      }
    }
    try {
      await db.delete(
        'notes_fts',
        where: 'note_id IN ($placeholders)',
        whereArgs: ids,
      );
    } catch (_) {
      // FTS5 is optional on some SQLite builds.
    }
    await db.transaction((txn) async {
      final count = await txn.delete(
        'notes',
        where:
            'id IN ($placeholders) AND deleted_at IS NOT NULL AND deleted_at < ?',
        whereArgs: [...ids, cutoff],
      );
      if (count > 0) {
        await txn.insert('trash_cleanup_log', {
          'id': DateTime.now().microsecondsSinceEpoch.toString(),
          'cleaned_at': DateTime.now().toIso8601String(),
          'deleted_count': count,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<void> _ensureLocalAuthSchema(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS local_users (
      id TEXT PRIMARY KEY,
      remote_id TEXT,
      full_name TEXT NOT NULL,
      username TEXT NOT NULL COLLATE NOCASE UNIQUE,
      email TEXT,
      password_hash TEXT NOT NULL,
      password_salt TEXT NOT NULL,
      password_iterations INTEGER NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      last_login_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL DEFAULT ''
    )''');
    final userColumns = await db.rawQuery('PRAGMA table_info(local_users)');
    final existingCols = userColumns
        .map((column) => column['name'] as String)
        .toSet();
    Future<void> addUserColumn(String name, String definition) async {
      if (!existingCols.contains(name)) {
        await db.execute('ALTER TABLE local_users ADD COLUMN $name $definition');
      }
    }

    await addUserColumn('remote_id', 'TEXT');
    await addUserColumn('email', 'TEXT');
    await addUserColumn('is_active', 'INTEGER NOT NULL DEFAULT 1');
    await addUserColumn('last_login_at', 'TEXT');
    await addUserColumn('updated_at', "TEXT NOT NULL DEFAULT ''");

    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_local_users_username ON local_users(username COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_local_users_remote_id ON local_users(remote_id) WHERE remote_id IS NOT NULL',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_local_users_email ON local_users(email COLLATE NOCASE) WHERE email IS NOT NULL',
    );
  }

  Future<void> _removeLegacySyncSchema(Database db) async {
    // Clean up triggers from the abandoned first sync prototype.
    for (final name in <String>[
      'trg_notes_insert',
      'trg_notes_update',
      'trg_notes_delete',
      'trg_folders_insert',
      'trg_folders_update',
      'trg_folders_delete',
      'trg_tags_insert',
      'trg_tags_update',
      'trg_tags_delete',
      'trg_checklist_insert',
      'trg_checklist_update',
      'trg_checklist_delete',
      'trg_versions_insert',
      'trg_versions_delete',
      'trg_note_tags_insert',
      'trg_note_tags_delete',
    ]) {
      await db.execute('DROP TRIGGER IF EXISTS $name');
    }
    await db.execute('DROP TABLE IF EXISTS sync_records');
  }

  /// Durable revisions and fingerprints for automatic SQLite/PostgreSQL sync.
  Future<void> _ensureCloudSyncSchema(Database db) async {
    final existingColumns = await db.rawQuery(
      'PRAGMA table_info(sync_metadata)',
    );
    const requiredColumns = {
      'resource_key',
      'fingerprint',
      'revision',
      'dirty',
      'updated_at',
    };
    if (existingColumns.isNotEmpty &&
        !requiredColumns.every(
          (name) => existingColumns.any((column) => column['name'] == name),
        )) {
      await db.execute('DROP TABLE sync_metadata');
    }
    await db.execute('''CREATE TABLE IF NOT EXISTS sync_metadata (
      resource_key TEXT PRIMARY KEY,
      fingerprint TEXT NOT NULL DEFAULT '',
      revision INTEGER NOT NULL DEFAULT 0,
      dirty INTEGER NOT NULL DEFAULT 0,
      updated_at TEXT NOT NULL
    )''');
  }

  /// Permanently deletes all notes, books, tags, versions, attachments, and search index.
  Future<void> deleteAllData({bool resetSettings = false}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('note_tags');
      await txn.delete('checklist_items');
      await txn.delete('note_versions');
      await txn.delete('attachments');
      await txn.delete('notes');
      await txn.delete('folders');
      await txn.delete('tags');
      try {
        await txn.delete('notes_fts');
      } catch (_) {}
      if (resetSettings) {
        await txn.delete('settings');
      }
    });

    // Also delete any local attachments saved on disk
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final attachDir = Directory(
        p.join(docDir.path, 'LetNote', 'Attachments'),
      );
      if (await attachDir.exists()) {
        await attachDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  /// Close database instance
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
