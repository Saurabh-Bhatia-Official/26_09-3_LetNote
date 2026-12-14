package com.letnote.controller;

import com.letnote.dto.note.CreateNoteRequest;
import com.letnote.dto.note.NoteResponse;
import com.letnote.dto.note.UpdateNoteRequest;
import com.letnote.service.NoteService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/notes")
public class NoteController {

    private final NoteService noteService;

    public NoteController(NoteService noteService) {
        this.noteService = noteService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public NoteResponse create(
            @AuthenticationPrincipal UUID userId,
            @Valid @RequestBody CreateNoteRequest request
    ) {
        return noteService.create(userId, request);
    }

    @GetMapping
    public Page<NoteResponse> getAll(
            @AuthenticationPrincipal UUID userId,
            @PageableDefault(
                    size = 20,
                    sort = "updatedAt",
                    direction = Sort.Direction.DESC
            ) Pageable pageable
    ) {
        return noteService.getAll(userId, pageable);
    }

    @GetMapping("/search")
    public Page<NoteResponse> search(
            @AuthenticationPrincipal UUID userId,
            @RequestParam(name = "q", required = false) String q,
            @RequestParam(name = "noteType", required = false) String noteType,
            @RequestParam(name = "folderId", required = false) UUID folderId,
            @RequestParam(name = "pinned", required = false) Boolean pinned,
            @RequestParam(name = "favorite", required = false) Boolean favorite,
            @RequestParam(name = "archived", required = false) Boolean archived,
            @PageableDefault(
                    size = 20,
                    sort = "updatedAt",
                    direction = Sort.Direction.DESC
            ) Pageable pageable
    ) {
        return noteService.search(
                userId,
                q,
                noteType,
                folderId,
                pinned,
                favorite,
                archived,
                pageable
        );
    }

    @GetMapping("/{noteId}")
    public NoteResponse getOne(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("noteId") UUID noteId
    ) {
        return noteService.getOne(userId, noteId);
    }

    @PutMapping("/{noteId}")
    public NoteResponse update(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("noteId") UUID noteId,
            @Valid @RequestBody UpdateNoteRequest request
    ) {
        return noteService.update(userId, noteId, request);
    }

    @DeleteMapping("/{noteId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("noteId") UUID noteId
    ) {
        noteService.delete(userId, noteId);
    }
    @GetMapping("/{noteId}/versions")
public java.util.List<com.letnote.dto.note.NoteVersionResponse> getVersions(
    @AuthenticationPrincipal UUID userId,
    @PathVariable("noteId") UUID noteId
) {
    return noteService.getVersions(userId, noteId);
}

@PostMapping("/{noteId}/versions/{versionId}/restore")
public NoteResponse restoreVersion(
    @AuthenticationPrincipal UUID userId,
    @PathVariable("noteId") UUID noteId,
    @PathVariable("versionId") UUID versionId
) {
    return noteService.restoreVersion(userId, noteId, versionId);
}
}