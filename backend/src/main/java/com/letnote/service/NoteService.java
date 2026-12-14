package com.letnote.service;

import com.letnote.dto.note.CreateNoteRequest;
import com.letnote.dto.note.NoteResponse;
import com.letnote.dto.note.NoteVersionResponse;
import com.letnote.dto.note.UpdateNoteRequest;
import com.letnote.model.Note;
import com.letnote.model.NoteVersion;
import com.letnote.repository.NoteRepository;
import com.letnote.repository.NoteVersionRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class NoteService {

    private final NoteRepository noteRepository;
    private final NoteVersionRepository noteVersionRepository;
    private final AuditService auditService;

    public NoteService(
        NoteRepository noteRepository,
        NoteVersionRepository noteVersionRepository,
        AuditService auditService
    ) {
        this.noteRepository = noteRepository;
        this.noteVersionRepository = noteVersionRepository;
        this.auditService = auditService;
    }

    @Transactional
    public NoteResponse create(UUID userId, CreateNoteRequest request) {
        Note note = new Note(
            userId,
            request.folderId(),
            request.title().trim(),
            request.body(),
            request.noteType().trim(),
            request.pinned(),
            request.favorite(),
            request.archived()
        );

        Note savedNote = noteRepository.save(note);

        auditService.record(
            userId,
            "NOTE_CREATED",
            "NOTE",
            savedNote.getId()
        );

        return NoteResponse.from(savedNote);
    }

    @Transactional(readOnly = true)
    public Page<NoteResponse> getAll(UUID userId, Pageable pageable) {
        return noteRepository
            .findAllByUserIdAndDeletedAtIsNull(userId, pageable)
            .map(NoteResponse::from);
    }

    @Transactional(readOnly = true)
    public NoteResponse getOne(UUID userId, UUID noteId) {
        return NoteResponse.from(findOwnedNote(userId, noteId));
    }

    @Transactional
    public NoteResponse update(
        UUID userId,
        UUID noteId,
        UpdateNoteRequest request
    ) {
        Note note = findOwnedNote(userId, noteId);

        saveVersionSnapshot(note);

        note.update(
            request.folderId(),
            request.title().trim(),
            request.body(),
            request.noteType().trim(),
            request.pinned(),
            request.favorite(),
            request.archived()
        );

        Note savedNote = noteRepository.save(note);

        auditService.record(
            userId,
            "NOTE_UPDATED",
            "NOTE",
            savedNote.getId()
        );

        return NoteResponse.from(savedNote);
    }

    @Transactional
    public void delete(UUID userId, UUID noteId) {
        Note note = findOwnedNote(userId, noteId);
        note.softDelete();
        noteRepository.save(note);

        auditService.record(
            userId,
            "NOTE_DELETED",
            "NOTE",
            noteId
        );
    }

    @Transactional(readOnly = true)
    public List<NoteVersionResponse> getVersions(
        UUID userId,
        UUID noteId
    ) {
        findOwnedNote(userId, noteId);

        return noteVersionRepository
            .findAllByNoteIdAndUserIdOrderByCreatedAtDesc(noteId, userId)
            .stream()
            .map(NoteVersionResponse::from)
            .toList();
    }

    @Transactional
    public NoteResponse restoreVersion(
        UUID userId,
        UUID noteId,
        UUID versionId
    ) {
        Note note = findOwnedNote(userId, noteId);

        NoteVersion oldVersion = noteVersionRepository
            .findByIdAndNoteIdAndUserId(versionId, noteId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Note version not found"
            ));

        saveVersionSnapshot(note);

        note.update(
            oldVersion.getFolderId(),
            oldVersion.getTitle(),
            oldVersion.getBody(),
            oldVersion.getNoteType(),
            oldVersion.isPinned(),
            oldVersion.isFavorite(),
            oldVersion.isArchived()
        );

        Note savedNote = noteRepository.save(note);

        auditService.record(
            userId,
            "NOTE_VERSION_RESTORED",
            "NOTE",
            savedNote.getId()
        );

        return NoteResponse.from(savedNote);
    }

    @Transactional(readOnly = true)
    public Page<NoteResponse> search(
        UUID userId,
        String q,
        String noteType,
        UUID folderId,
        Boolean pinned,
        Boolean favorite,
        Boolean archived,
        Pageable pageable
    ) {
        String normalizedQuery =
            q == null || q.isBlank() ? null : q.trim();

        String normalizedNoteType =
            noteType == null || noteType.isBlank()
                ? null
                : noteType.trim();

        return noteRepository.searchNotes(
            userId,
            normalizedQuery,
            normalizedNoteType,
            folderId,
            pinned,
            favorite,
            archived,
            pageable
        ).map(NoteResponse::from);
    }

    private void saveVersionSnapshot(Note note) {
        noteVersionRepository.save(new NoteVersion(note));
    }

    private Note findOwnedNote(UUID userId, UUID noteId) {
        return noteRepository
            .findByIdAndUserIdAndDeletedAtIsNull(noteId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Note not found"
            ));
    }
}