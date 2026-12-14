package com.letnote.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.letnote.dto.sync.SyncChangeResponse;
import com.letnote.dto.sync.SyncNotePayload;
import com.letnote.dto.sync.SyncOperationRequest;
import com.letnote.dto.sync.SyncPullResponse;
import com.letnote.dto.sync.SyncPushRequest;
import com.letnote.dto.sync.SyncPushResponse;
import com.letnote.model.Note;
import com.letnote.model.NoteVersion;
import com.letnote.repository.NoteRepository;
import com.letnote.repository.NoteVersionRepository;
import com.letnote.repository.SyncChangeRepository;
import com.letnote.sync.SyncChange;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class SyncService {

    private static final int PAGE_SIZE = 500;

    private final SyncChangeRepository syncChangeRepository;
    private final NoteRepository noteRepository;
    private final NoteVersionRepository noteVersionRepository;
    private final ObjectMapper objectMapper;
    private final AuditService auditService;

    public SyncService(
        SyncChangeRepository syncChangeRepository,
        NoteRepository noteRepository,
        NoteVersionRepository noteVersionRepository,
        ObjectMapper objectMapper,
        AuditService auditService
    ) {
        this.syncChangeRepository = syncChangeRepository;
        this.noteRepository = noteRepository;
        this.noteVersionRepository = noteVersionRepository;
        this.objectMapper = objectMapper;
        this.auditService = auditService;
    }

    @Transactional
    public SyncPushResponse push(UUID userId, SyncPushRequest request) {
        int accepted = 0;

        for (SyncOperationRequest operation : request.operations()) {
            boolean alreadyReceived =
                syncChangeRepository.existsByUserIdAndDeviceIdAndOperationId(
                    userId,
                    request.deviceId(),
                    operation.operationId()
                );

            if (alreadyReceived) {
                continue;
            }

            applyOperation(userId, operation);

            SyncChange change = new SyncChange(
                userId,
                request.deviceId(),
                operation.operationId(),
                operation.entityType(),
                operation.entityId(),
                operation.operation(),
                operation.baseVersion(),
                operation.payload()
            );

            syncChangeRepository.save(change);

            auditService.record(
                userId,
                "SYNC_NOTE_" + operation.operation(),
                operation.entityType(),
                operation.entityId()
            );

            accepted++;
        }

        Long latestCursor = syncChangeRepository
            .findFirstByUserIdOrderByIdDesc(userId)
            .map(SyncChange::getId)
            .orElse(null);

        int duplicates = request.operations().size() - accepted;

        return new SyncPushResponse(
            request.operations().size(),
            accepted,
            duplicates,
            latestCursor
        );
    }

    @Transactional(readOnly = true)
    public SyncPullResponse pull(UUID userId, Long cursor) {
        long startingCursor = cursor == null ? 0L : cursor;

        List<SyncChange> fetched =
            syncChangeRepository
                .findTop501ByUserIdAndIdGreaterThanOrderByIdAsc(
                    userId,
                    startingCursor
                );

        boolean hasMore = fetched.size() > PAGE_SIZE;

        List<SyncChangeResponse> changes = fetched
            .stream()
            .limit(PAGE_SIZE)
            .map(SyncChangeResponse::from)
            .toList();

        Long nextCursor = changes.isEmpty()
            ? startingCursor
            : changes.get(changes.size() - 1).cursor();

        return new SyncPullResponse(changes, nextCursor, hasMore);
    }

    private void applyOperation(
        UUID userId,
        SyncOperationRequest operation
    ) {
        switch (operation.operation()) {
            case "CREATE" -> createNote(userId, operation);
            case "UPDATE" -> updateNote(userId, operation);
            case "DELETE" -> deleteNote(userId, operation);
            default -> throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Unsupported sync operation"
            );
        }
    }

    private void createNote(
        UUID userId,
        SyncOperationRequest operation
    ) {
        if (noteRepository.existsById(operation.entityId())) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "A note with this ID already exists"
            );
        }

        SyncNotePayload payload = readPayload(operation);

        Note note = new Note(
            operation.entityId(),
            userId,
            payload.folderId(),
            payload.title(),
            payload.body(),
            payload.noteType(),
            payload.pinned(),
            payload.favorite(),
            payload.archived()
        );

        noteRepository.save(note);
    }

    private void updateNote(
        UUID userId,
        SyncOperationRequest operation
    ) {
        Note note = findOwnedNote(userId, operation.entityId());
        checkVersion(note, operation.baseVersion());

        saveVersionSnapshot(note);

        SyncNotePayload payload = readPayload(operation);

        note.update(
            payload.folderId(),
            payload.title(),
            payload.body(),
            payload.noteType(),
            payload.pinned(),
            payload.favorite(),
            payload.archived()
        );

        noteRepository.save(note);
    }

    private void deleteNote(
        UUID userId,
        SyncOperationRequest operation
    ) {
        Note note = findOwnedNote(userId, operation.entityId());
        checkVersion(note, operation.baseVersion());

        saveVersionSnapshot(note);
        note.softDelete();
        noteRepository.save(note);
    }

    private SyncNotePayload readPayload(
        SyncOperationRequest operation
    ) {
        try {
            SyncNotePayload payload = objectMapper.convertValue(
                operation.payload(),
                SyncNotePayload.class
            );

            if (
                payload.title() == null
                    || payload.title().isBlank()
                    || payload.title().length() > 300
                    || payload.body() == null
                    || payload.noteType() == null
                    || payload.noteType().isBlank()
                    || payload.noteType().length() > 50
                    || payload.pinned() == null
                    || payload.favorite() == null
                    || payload.archived() == null
            ) {
                throw new IllegalArgumentException("Invalid note payload");
            }

            return payload;
        } catch (IllegalArgumentException exception) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Sync note payload is invalid"
            );
        }
    }

    private Note findOwnedNote(UUID userId, UUID noteId) {
        return noteRepository
            .findByIdAndUserIdAndDeletedAtIsNull(noteId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Note not found"
            ));
    }

    private void checkVersion(Note note, Long baseVersion) {
        if (baseVersion == null) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "baseVersion is required for update and delete"
            );
        }

        if (note.getVersion() != baseVersion) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Note changed on the server. Pull latest changes first."
            );
        }
    }

    private void saveVersionSnapshot(Note note) {
        noteVersionRepository.save(new NoteVersion(note));
    }
}