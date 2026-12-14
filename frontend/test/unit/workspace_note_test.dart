import 'package:flutter_test/flutter_test.dart';
import 'package:let_note/data/models/note_model.dart';
import 'package:let_note/domain/entities/note.dart';

void main() {
  group('Note workspace persistence', () {
    final createdAt = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final note = Note(
      id: 'note-1',
      title: 'Study notes',
      bodyDelta: 'Course outline',
      workspaceId: 'workspace-study',
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    test('workspace id survives model serialization', () {
      final restored = NoteModel.fromMap(NoteModel.fromEntity(note).toMap());

      expect(restored.workspaceId, 'workspace-study');
      expect(restored.title, 'Study notes');
    });

    test('copyWith preserves workspace unless explicitly cleared', () {
      expect(note.copyWith(title: 'Updated').workspaceId, 'workspace-study');
      expect(note.copyWith(setWorkspaceIdNull: true).workspaceId, isNull);
    });
  });
}
