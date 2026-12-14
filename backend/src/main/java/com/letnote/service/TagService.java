package com.letnote.service;

import com.letnote.dto.tag.CreateTagRequest;
import com.letnote.dto.tag.TagResponse;
import com.letnote.dto.tag.UpdateTagRequest;
import com.letnote.model.Note;
import com.letnote.model.Tag;
import com.letnote.repository.NoteRepository;
import com.letnote.repository.TagRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class TagService {

    private static final String DEFAULT_COLOR = "#64748B";

    private final TagRepository tagRepository;
    private final NoteRepository noteRepository;
    private final AuditService auditService;

    public TagService(
        TagRepository tagRepository,
        NoteRepository noteRepository,
        AuditService auditService
    ) {
        this.tagRepository = tagRepository;
        this.noteRepository = noteRepository;
        this.auditService = auditService;
    }

    @Transactional
    public TagResponse createTag(UUID userId, CreateTagRequest request) {
        String name = request.getName().trim();

        if (tagRepository.findByUserIdAndNameIgnoreCase(userId, name).isPresent()) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "A tag with this name already exists"
            );
        }

        Tag tag = new Tag();
        tag.setName(name);
        tag.setColor(
            request.getColor() == null || request.getColor().isBlank()
                ? DEFAULT_COLOR
                : request.getColor()
        );
        tag.setUserId(userId);

        Tag savedTag = tagRepository.save(tag);

        auditService.record(
            userId,
            "TAG_CREATED",
            "TAG",
            savedTag.getId()
        );

        return TagResponse.from(savedTag);
    }

    @Transactional(readOnly = true)
    public List<TagResponse> getTags(UUID userId) {
        return tagRepository.findAllByUserIdOrderByNameAsc(userId)
            .stream()
            .map(TagResponse::from)
            .toList();
    }

    @Transactional
    public TagResponse updateTag(
        UUID userId,
        UUID tagId,
        UpdateTagRequest request
    ) {
        Tag tag = getOwnedTag(userId, tagId);
        String name = request.getName().trim();

        tagRepository.findByUserIdAndNameIgnoreCase(userId, name)
            .filter(existing -> !existing.getId().equals(tagId))
            .ifPresent(existing -> {
                throw new ResponseStatusException(
                    HttpStatus.CONFLICT,
                    "A tag with this name already exists"
                );
            });

        tag.setName(name);

        if (request.getColor() != null && !request.getColor().isBlank()) {
            tag.setColor(request.getColor());
        }

        Tag savedTag = tagRepository.save(tag);

        auditService.record(
            userId,
            "TAG_UPDATED",
            "TAG",
            savedTag.getId()
        );

        return TagResponse.from(savedTag);
    }

    @Transactional
    public void deleteTag(UUID userId, UUID tagId) {
        Tag tag = getOwnedTag(userId, tagId);
        tagRepository.delete(tag);

        auditService.record(
            userId,
            "TAG_DELETED",
            "TAG",
            tagId
        );
    }

    @Transactional(readOnly = true)
    public List<TagResponse> getTagsForNote(UUID userId, UUID noteId) {
        getOwnedNote(userId, noteId);

        return tagRepository
            .findAllByUserIdAndNotes_IdOrderByNameAsc(userId, noteId)
            .stream()
            .map(TagResponse::from)
            .toList();
    }

    @Transactional
    public TagResponse addTagToNote(
        UUID userId,
        UUID noteId,
        UUID tagId
    ) {
        Note note = getOwnedNote(userId, noteId);
        Tag tag = getOwnedTag(userId, tagId);

        tag.getNotes().add(note);
        Tag savedTag = tagRepository.save(tag);

        auditService.record(
            userId,
            "TAG_ADDED_TO_NOTE",
            "NOTE",
            noteId
        );

        return TagResponse.from(savedTag);
    }

    @Transactional
    public void removeTagFromNote(
        UUID userId,
        UUID noteId,
        UUID tagId
    ) {
        Note note = getOwnedNote(userId, noteId);
        Tag tag = getOwnedTag(userId, tagId);

        tag.getNotes().remove(note);
        tagRepository.save(tag);

        auditService.record(
            userId,
            "TAG_REMOVED_FROM_NOTE",
            "NOTE",
            noteId
        );
    }

    private Tag getOwnedTag(UUID userId, UUID tagId) {
        return tagRepository.findByIdAndUserId(tagId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Tag not found"
            ));
    }

    private Note getOwnedNote(UUID userId, UUID noteId) {
        return noteRepository.findByIdAndUserId(noteId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Note not found"
            ));
    }
}