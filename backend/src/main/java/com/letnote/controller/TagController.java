package com.letnote.controller;

import com.letnote.dto.tag.CreateTagRequest;
import com.letnote.dto.tag.TagResponse;
import com.letnote.dto.tag.UpdateTagRequest;
import com.letnote.service.TagService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
public class TagController {

    private final TagService tagService;

    public TagController(TagService tagService) {
        this.tagService = tagService;
    }

    @PostMapping("/tags")
    public ResponseEntity<TagResponse> createTag(
            @AuthenticationPrincipal UUID userId,
            @Valid @RequestBody CreateTagRequest request
    ) {
        return ResponseEntity
                .status(HttpStatus.CREATED)
                .body(tagService.createTag(userId, request));
    }

    @GetMapping("/tags")
    public List<TagResponse> getTags(
            @AuthenticationPrincipal UUID userId
    ) {
        return tagService.getTags(userId);
    }

    @PutMapping("/tags/{tagId}")
    public TagResponse updateTag(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("tagId") UUID tagId,
            @Valid @RequestBody UpdateTagRequest request
    ) {
        return tagService.updateTag(userId, tagId, request);
    }

    @DeleteMapping("/tags/{tagId}")
    public ResponseEntity<Void> deleteTag(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("tagId") UUID tagId
    ) {
        tagService.deleteTag(userId, tagId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/notes/{noteId}/tags")
    public List<TagResponse> getTagsForNote(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("noteId") UUID noteId
    ) {
        return tagService.getTagsForNote(userId, noteId);
    }

    @PostMapping("/notes/{noteId}/tags/{tagId}")
    public TagResponse addTagToNote(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("noteId") UUID noteId,
            @PathVariable("tagId") UUID tagId
    ) {
        return tagService.addTagToNote(userId, noteId, tagId);
    }

    @DeleteMapping("/notes/{noteId}/tags/{tagId}")
    public ResponseEntity<Void> removeTagFromNote(
            @AuthenticationPrincipal UUID userId,
            @PathVariable("noteId") UUID noteId,
            @PathVariable("tagId") UUID tagId
    ) {
        tagService.removeTagFromNote(userId, noteId, tagId);
        return ResponseEntity.noContent().build();
    }
}