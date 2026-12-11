package com.letnote.service;

import com.letnote.dto.note.CreateNoteRequest;
import com.letnote.dto.note.NoteResponse;
import com.letnote.dto.note.UpdateNoteRequest;
import com.letnote.model.Note;
import com.letnote.repository.NoteRepository;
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

    public NoteService(NoteRepository noteRepository) {
        this.noteRepository = noteRepository;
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

        return NoteResponse.from(noteRepository.save(note));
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

        note.update(
            request.folderId(),
            request.title().trim(),
            request.body(),
            request.noteType().trim(),
            request.pinned(),
            request.favorite(),
            request.archived()
        );

        return NoteResponse.from(noteRepository.save(note));
    }

    @Transactional
    public void delete(UUID userId, UUID noteId) {
        Note note = findOwnedNote(userId, noteId);
        note.softDelete();
        noteRepository.save(note);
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