import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../auth/auth_session.dart';
import '../../data/datasources/database_helper.dart';
import '../utils/text_utils.dart';
import 'letnote_api_client.dart';

/// Automatically migrates/synchronizes safe application rows between the
/// device SQLite database and the authenticated Spring/PostgreSQL API.
///
/// The engine is a bi-directional, revision-based mirror:
///
/// * **Pull** — the server change feed (`/sync/changes`) is followed from a
///   durable sequence cursor until it is exhausted. Rows this device has not
///   modified are applied; rows modified locally (or still waiting to be
///   pushed) keep their local copy and are re-sent on the next push.
/// * **Push** — rows whose content differs from the last synced fingerprint are
///   uploaded in batches with the server revision they were based on. A 409
///   conflict refreshes the server revision and retries on a later pass, so a
///   conflict can never wedge the sync loop.
/// * **Deletes** — rows tracked remotely that no longer exist locally are sent
///   as tombstones. Soft-deleted notes stay in SQLite (Trash), so emptying the
///   Trash is what deletes them remotely.
///
/// SQLite remains writable while offline; a failed pass leaves fingerprints
/// untouched so the next resume/interval retries. Demo sessions never sync.
class AutomaticSyncService {
  AutomaticSyncService._();

  static final LetNoteApiClient _api = LetNoteApiClient.shared;
  static bool _running = false;

  /// Tables mirrored to the server, in dependency (insert) order.
  static const _tables = <String>[
    'workspaces',
    'folders',
    'tags',
    'notes',
    'note_tags',
    'checklist_items',
    'note_versions',
    'productivity_tasks',
    'habits',
    'habit_logs',
    'productivity_goals',
    'focus_sessions',
    'calendar_events',
    'daily_plans',
    'page_blocks',
    'page_activity',
    'page_favorites',
    'custom_databases',
    'database_properties',
    'database_views',
    'custom_database_rows',
  ];

  static const _cursorKey = '__server_cursor__';
  static const _maxBatch = 200;
  static const _maxPullPages = 50;

  /// The server stores the resource key in `client_id VARCHAR(100)`; longer keys
  /// would be rejected on every push, so such rows are skipped instead.
  static const _maxResourceKeyLength = 100;

  static Future<void> sync(AuthSession session) async {
    if (_running || !session.canSync) return;
    _running = true;
    _api.setTokens(
      accessToken: session.apiAccessToken,
      refreshToken: session.apiRefreshToken,
    );
    try {
      final db = await DatabaseHelper.instance.database;
      await _pullServerChanges(db);
      await _pushLocalRows(db);
      await _rebuildSearchIndex(db);
    } on MissingPluginException {
      // The platform SQLite plugin is unavailable (for example a desktop build
      // without FFI initialisation). Local-only operation continues.
      debugPrint('LetNote automatic sync unavailable on this platform.');
    } catch (error, stack) {
      debugPrint('LetNote automatic sync deferred: $error\n$stack');
    } finally {
      _running = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Pull
  // ---------------------------------------------------------------------------

  static Future<void> _pullServerChanges(Database db) async {
    var cursor = await _readCursor(db);
    var indexChanged = false;
    for (var page = 0; page < _maxPullPages; page++) {
      final result = await _api.changes(sinceSeq: cursor);
      final changes = (result['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (changes.isEmpty) break;
      changes.sort(_changeOrder);
      var newest = cursor;
      for (final change in changes) {
        final seq = (change['seq'] as num?)?.toInt() ?? 0;
        if (seq > newest) newest = seq;
        if (change['type'] != 'sqlite-rows') continue;
        if (await _applyRemoteChange(db, change)) indexChanged = true;
      }
      if (newest <= cursor) break;
      cursor = newest;
      await _saveMetadata(
        db,
        _cursorKey,
        fingerprint: '$cursor',
        revision: 0,
        dirty: 0,
      );
      if (result['hasMore'] != true) break;
    }
    if (indexChanged) await _rebuildSearchIndex(db);
  }

  /// Parents before children on apply; children before parents on delete.
  static int _changeOrder(Map<String, dynamic> a, Map<String, dynamic> b) {
    final aData = _asMap(a['data']);
    final bData = _asMap(b['data']);
    final aTable = _orderOf(aData['table']);
    final bTable = _orderOf(bData['table']);
    final aDeleted = a['deleted'] == true;
    final bDeleted = b['deleted'] == true;
    if (aDeleted != bDeleted) return aDeleted ? 1 : -1;
    if (aDeleted && bDeleted) return bTable.compareTo(aTable);
    final tableComparison = aTable.compareTo(bTable);
    if (tableComparison != 0) return tableComparison;
    final aValues = _asMap(aData['values']);
    final bValues = _asMap(bData['values']);
    return '${aValues['created_at'] ?? ''}'.compareTo(
      '${bValues['created_at'] ?? ''}',
    );
  }

  static int _orderOf(Object? table) {
    final index = _tables.indexOf('$table');
    return index < 0 ? _tables.length : index;
  }

  /// Applies one remote change. Returns whether the local search index changed.
  static Future<bool> _applyRemoteChange(
    Database db,
    Map<String, dynamic> change,
  ) async {
    final payload = _asMap(change['data']);
    final table = payload['table'];
    final key = payload['key'];
    final resourceKey = change['clientId']?.toString();
    if (table is! String ||
        !_tables.contains(table) ||
        key is! Map ||
        resourceKey == null) {
      return false;
    }
    final stringKey = key.map((name, value) => MapEntry('$name', value));
    if (_resourceKey(table, stringKey) != resourceKey) return false;
    final revision = (change['revision'] as num?)?.toInt() ?? 0;
    final metadata = await _metadata(db, resourceKey);
    final knownRevision = (metadata?['revision'] as int?) ?? 0;
    final dirty = metadata?['dirty'] == 1;
    if (revision > 0 && revision <= knownRevision && !dirty) return false;

    final local = await _findLocal(db, table, stringKey);
    final touchedIndex =
        table == 'notes' || table == 'note_tags' || table == 'tags';

    if (change['deleted'] == true) {
      // Local edit not yet pushed: keep it; the push pass re-creates the row.
      if (dirty) return false;
      if (local != null) await _deleteLocal(db, table, stringKey);
      await _saveMetadata(
        db,
        resourceKey,
        fingerprint: '__deleted__',
        revision: revision,
        dirty: 0,
      );
      return touchedIndex && local != null;
    }

    final values = payload['values'];
    if (values is! Map) return false;
    final remoteValues = _safeValues(table, values);
    final remoteFingerprint = _fingerprint(remoteValues);

    if (local == null) {
      if (metadata?['fingerprint'] == '__deleted__') {
        // Deleted here while offline; the push pass sends the tombstone.
        return false;
      }
      await _upsertLocal(db, table, stringKey, remoteValues);
      await _saveMetadata(
        db,
        resourceKey,
        fingerprint: remoteFingerprint,
        revision: revision,
        dirty: 0,
      );
      return touchedIndex;
    }

    final localFingerprint = _fingerprint(_safeValues(table, local));
    final localChanged = metadata == null
        ? localFingerprint != remoteFingerprint
        : dirty || localFingerprint != metadata['fingerprint'];
    if (localChanged) {
      // Keep the local copy; the push pass re-sends it against the revision
      // the server just reported.
      await _saveMetadata(
        db,
        resourceKey,
        fingerprint: localFingerprint,
        revision: revision,
        dirty: 1,
      );
      return false;
    }
    if (localFingerprint == remoteFingerprint) {
      await _saveMetadata(
        db,
        resourceKey,
        fingerprint: remoteFingerprint,
        revision: revision,
        dirty: 0,
      );
      return false;
    }
    await _upsertLocal(db, table, stringKey, remoteValues);
    await _saveMetadata(
      db,
      resourceKey,
      fingerprint: remoteFingerprint,
      revision: revision,
      dirty: 0,
    );
    return touchedIndex;
  }

  // ---------------------------------------------------------------------------
  // Push
  // ---------------------------------------------------------------------------

  static Future<void> _pushLocalRows(Database db) async {
    for (final table in _tables) {
      final columns = await _primaryKeyColumns(db, table);
      if (columns.isEmpty) continue;
      final rows = await db.query(table);
      final localKeys = <String>{};
      final pendingUpserts = <_PendingUpsert>[];
      for (final row in rows) {
        final key = {for (final column in columns) column: row[column]};
        if (key.values.any((value) => value == null)) continue;
        final resourceKey = _resourceKey(table, key);
        if (resourceKey.length > _maxResourceKeyLength) continue;
        localKeys.add(resourceKey);
        final values = _safeValues(table, row);
        final fingerprint = _fingerprint(values);
        final metadata = await _metadata(db, resourceKey);
        if (metadata != null &&
            metadata['fingerprint'] == fingerprint &&
            metadata['dirty'] != 1) {
          continue;
        }
        pendingUpserts.add(
          _PendingUpsert(
            resourceKey: resourceKey,
            fingerprint: fingerprint,
            revision: (metadata?['revision'] as int?) ?? 0,
            data: {'table': table, 'key': key, 'values': values},
          ),
        );
      }

      // Deletes: remote-tracked rows that no longer exist locally. Rows idling
      // in the Trash still exist in SQLite, so they are not deleted here.
      final pendingDeletes = <String>[];
      final known = await db.query(
        'sync_metadata',
        columns: ['resource_key', 'fingerprint'],
        where: 'resource_key LIKE ?',
        whereArgs: ['$table:%'],
      );
      for (final metadata in known) {
        final resourceKey = metadata['resource_key'] as String;
        if (localKeys.contains(resourceKey) ||
            metadata['fingerprint'] == '__deleted__') {
          continue;
        }
        pendingDeletes.add(resourceKey);
      }

      // Batch so a large local database uses a few requests, not one per row.
      for (
        var offset = 0;
        offset < pendingUpserts.length;
        offset += _maxBatch
      ) {
        final chunk = pendingUpserts.skip(offset).take(_maxBatch).toList();
        await _pushBatch(db, table, chunk, const []);
      }
      for (
        var offset = 0;
        offset < pendingDeletes.length;
        offset += _maxBatch
      ) {
        final chunk = pendingDeletes.skip(offset).take(_maxBatch).toList();
        await _pushBatch(db, table, const [], chunk);
      }
    }
  }

  static Future<void> _pushBatch(
    Database db,
    String table,
    List<_PendingUpsert> upserts,
    List<String> deletes,
  ) async {
    if (upserts.isEmpty && deletes.isEmpty) return;
    final Map<String, dynamic> result;
    try {
      result = await _api.batch(
        resourceType: 'sqlite-rows',
        upserts: [
          for (final item in upserts)
            {
              'clientId': item.resourceKey,
              'data': item.data,
              if (item.revision > 0) 'baseRevision': item.revision,
            },
        ],
        deletes: deletes,
      );
    } on LetNoteApiException catch (error) {
      if (error.isConflict) {
        // A whole batch 409 means the request was replayed after a partial
        // commit; leave the rows dirty and reconcile on the next pass.
        debugPrint('LetNote batch conflict for $table: ${error.message}');
        return;
      }
      rethrow;
    }

    final saved = (result['saved'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    final savedById = {
      for (final item in saved) item['clientId']?.toString(): item,
    };
    for (final item in upserts) {
      final remote = savedById[item.resourceKey];
      if (remote == null) continue;
      await _saveMetadata(
        db,
        item.resourceKey,
        fingerprint: item.fingerprint,
        revision: (remote['revision'] as num?)?.toInt() ?? item.revision + 1,
        dirty: 0,
      );
    }
    for (final resourceKey in deletes) {
      await _saveMetadata(
        db,
        resourceKey,
        fingerprint: '__deleted__',
        revision: 0,
        dirty: 0,
      );
    }

    // Conflicts: the server row moved on. Refresh the base revision and mark the
    // row dirty so a later pass re-sends the local content against it.
    final conflicts = (result['conflicts'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    final conflictIds = {
      for (final item in conflicts) item['clientId']?.toString(),
    };
    if (conflictIds.isNotEmpty) {
      final refreshed = await _api.changes(sinceSeq: 0, limit: 500);
      final serverRevisions = <String, int>{
        for (final change
            in (refreshed['items'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>())
          if (change['type'] == 'sqlite-rows')
            '${change['clientId']}': (change['revision'] as num?)?.toInt() ?? 0,
      };
      for (final item in upserts) {
        if (!conflictIds.contains(item.resourceKey)) continue;
        await _saveMetadata(
          db,
          item.resourceKey,
          fingerprint: item.fingerprint,
          revision: serverRevisions[item.resourceKey] ?? item.revision,
          dirty: 1,
        );
      }
    }

    final failed = result['failed'] as List<dynamic>? ?? const [];
    if (failed.isNotEmpty) {
      debugPrint('LetNote could not upload ${failed.length} $table row(s).');
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static Future<int> _readCursor(Database db) async {
    final cursorRows = await db.query(
      'sync_metadata',
      where: 'resource_key = ?',
      whereArgs: [_cursorKey],
      limit: 1,
    );
    if (cursorRows.isEmpty) return 0;
    return int.tryParse(cursorRows.first['fingerprint'] as String? ?? '') ?? 0;
  }

  static Future<List<String>> _primaryKeyColumns(
    Database db,
    String table,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info("$table")');
    final primary =
        info.where((column) => (column['pk'] as int? ?? 0) > 0).toList()
          ..sort((a, b) => (a['pk'] as int).compareTo(b['pk'] as int));
    return primary.map((column) => column['name'] as String).toList();
  }

  static String _resourceKey(String table, Map<String, Object?> key) {
    final digest = sha256.convert(utf8.encode(jsonEncode(key))).toString();
    return '$table:$digest';
  }

  /// Normalises any JSON map (including nested `LinkedHashMap`) to string keys.
  static Map<String, dynamic> _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, item) => MapEntry('$key', item));
    }
    return const {};
  }

  /// Strips device-local columns and locked bodies before uploading.
  static Map<String, dynamic> _safeValues(String table, Map values) {
    final output = <String, dynamic>{};
    for (final entry in values.entries) {
      final name = '${entry.key}';
      if (name == 'user_id' || name == 'file_path') continue;
      if (table == 'notes' &&
          values['is_locked'] == 1 &&
          name == 'body_delta') {
        output[name] = '';
        continue;
      }
      final value = entry.value;
      if (value == null || value is String || value is num || value is bool) {
        output[name] = value;
      } else if (value is List<int>) {
        output[name] = base64Encode(value);
      } else {
        output[name] = value.toString();
      }
    }
    return output;
  }

  static String _fingerprint(Map<String, dynamic> values) {
    final keys = values.keys.toList()..sort();
    return sha256
        .convert(
          utf8.encode(jsonEncode({for (final key in keys) key: values[key]})),
        )
        .toString();
  }

  static String _where(Map<String, Object?> key) =>
      key.keys.map((column) => '"$column" = ?').join(' AND ');

  static List<Object?> _whereArgs(Map<String, Object?> key) =>
      key.values.toList();

  static Future<Map<String, Object?>?> _findLocal(
    Database db,
    String table,
    Map<String, Object?> key,
  ) async {
    final rows = await db.query(
      table,
      where: _where(key),
      whereArgs: _whereArgs(key),
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  static Future<void> _upsertLocal(
    Database db,
    String table,
    Map<String, Object?> key,
    Map<String, dynamic> values,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info("$table")');
    final validColumns = columns
        .map((column) => column['name'] as String)
        .toSet();
    final filtered = Map<String, Object?>.fromEntries(
      values.entries
          .where((entry) => validColumns.contains(entry.key))
          .map((entry) => MapEntry(entry.key, entry.value)),
    );
    final count = await db.update(
      table,
      filtered,
      where: _where(key),
      whereArgs: _whereArgs(key),
    );
    if (count == 0) {
      await db.insert(
        table,
        filtered,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  static Future<void> _deleteLocal(
    Database db,
    String table,
    Map<String, Object?> key,
  ) async => db.delete(table, where: _where(key), whereArgs: _whereArgs(key));

  static Future<Map<String, Object?>?> _metadata(
    Database db,
    String resourceKey,
  ) async {
    final rows = await db.query(
      'sync_metadata',
      where: 'resource_key = ?',
      whereArgs: [resourceKey],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  static Future<void> _saveMetadata(
    Database db,
    String resourceKey, {
    required String fingerprint,
    required int revision,
    required int dirty,
  }) async {
    await db.insert('sync_metadata', {
      'resource_key': resourceKey,
      'fingerprint': fingerprint,
      'revision': revision,
      'dirty': dirty,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> _rebuildSearchIndex(Database db) async {
    try {
      await db.delete('notes_fts');
      final notes = await db.query('notes');
      for (final note in notes) {
        final tags = await db.rawQuery(
          '''SELECT t.name FROM tags t
             INNER JOIN note_tags nt ON nt.tag_id = t.id
             WHERE nt.note_id = ?''',
          [note['id']],
        );
        await db.insert('notes_fts', {
          'note_id': note['id'],
          'title': note['title'] ?? '',
          'plain_text_body': TextUtils.stripMarkdown(
            note['is_locked'] == 1 ? '' : '${note['body_delta'] ?? ''}',
          ),
          'tag_names': tags.map((tag) => tag['name']).join(' '),
          'ocr_text': '',
        });
      }
    } catch (_) {
      // FTS5 is optional on some SQLite targets; repository fallback applies.
    }
  }
}

/// A local row queued for the next batch push.
class _PendingUpsert {
  const _PendingUpsert({
    required this.resourceKey,
    required this.fingerprint,
    required this.revision,
    required this.data,
  });

  final String resourceKey;
  final String fingerprint;
  final int revision;
  final Map<String, dynamic> data;
}
