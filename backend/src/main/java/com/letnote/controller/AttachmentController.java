package com.letnote.controller;

import com.letnote.dto.attachment.AttachmentResponse;
import com.letnote.service.AttachmentService;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/notes/{noteId}/attachments")
public class AttachmentController {

    private final AttachmentService attachmentService;

    public AttachmentController(AttachmentService attachmentService) {
        this.attachmentService = attachmentService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public AttachmentResponse upload(
        @AuthenticationPrincipal UUID userId,
        @PathVariable("noteId") UUID noteId,
        @RequestParam("file") MultipartFile file
    ) {
        return attachmentService.upload(userId, noteId, file);
    }

    @GetMapping
    public List<AttachmentResponse> getForNote(
        @AuthenticationPrincipal UUID userId,
        @PathVariable("noteId") UUID noteId
    ) {
        return attachmentService.getForNote(userId, noteId);
    }
}