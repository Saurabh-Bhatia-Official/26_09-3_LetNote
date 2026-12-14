import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/database_helper.dart';
import '../../domain/entities/note.dart';
import 'notes_provider.dart';

class DashboardData {
  final int totalNotes;
  final int pinnedCount;
  final int favoritesCount;
  final int trashCount;
  final int archivedCount;
  final List<Note> recentNotes;
  final List<Note> pinnedNotes;
  final List<Note> favoriteNotes;
  final List<Map<String, Object?>> recentActivity;
  final int totalWordCount;
  final int openChecklistsCount;
  final Map<String, int> noteTypeCounts;

  const DashboardData({
    this.totalNotes = 0,
    this.pinnedCount = 0,
    this.favoritesCount = 0,
    this.trashCount = 0,
    this.archivedCount = 0,
    this.recentNotes = const [],
    this.pinnedNotes = const [],
    this.favoriteNotes = const [],
    this.recentActivity = const [],
    this.totalWordCount = 0,
    this.openChecklistsCount = 0,
    this.noteTypeCounts = const {},
  });
}

final dashboardDataProvider = FutureProvider<DashboardData>((ref) async {
  final repo = ref.watch(noteRepositoryProvider);

  final totalNotes = await repo.getTotalNotesCount();
  final trashCount = await repo.getTrashNotesCount();
  final archivedCount = await repo.getArchivedNotesCount();

  // Fetch recent active notes
  final allActive = await repo.getNotes(
    includeArchived: false,
    includeTrash: false,
  );

  final pinned = allActive.where((n) => n.isPinned).toList();
  final favorites = allActive.where((n) => n.isFavorite).toList();
  final recent = allActive.take(10).toList();
  final db = await DatabaseHelper.instance.database;
  final recentActivity = await db.rawQuery('''
    SELECT a.note_id, a.action, a.occurred_at, n.title
    FROM page_activity a JOIN notes n ON n.id = a.note_id
    WHERE n.deleted_at IS NULL
    ORDER BY a.occurred_at DESC LIMIT 8
  ''');

  int wordCount = 0;
  int openTasks = 0;
  final typeCounts = <String, int>{};

  for (final note in allActive) {
    typeCounts.update(
      note.noteType.name,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    wordCount += note.wordCount;
    if (note.bodyDelta.contains('[ ]') || note.bodyDelta.contains('- [ ]')) {
      final matches = RegExp(r'\[\s\]').allMatches(note.bodyDelta).length;
      openTasks += matches;
    }
  }

  return DashboardData(
    totalNotes: totalNotes,
    pinnedCount: pinned.length,
    favoritesCount: favorites.length,
    trashCount: trashCount,
    archivedCount: archivedCount,
    recentNotes: recent,
    recentActivity: recentActivity,
    pinnedNotes: pinned,
    favoriteNotes: favorites,
    totalWordCount: wordCount,
    openChecklistsCount: openTasks,
    noteTypeCounts: typeCounts,
  );
});
