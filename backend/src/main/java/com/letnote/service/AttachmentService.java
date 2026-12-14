package com.letnote.service;

import com.letnote.dto.attachment.AttachmentResponse;
import com.letnote.model.Attachment;
import com.letnote.repository.AttachmentRepository;
import com.letnote.repository.NoteRepository;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AttachmentService {

    private static final long MAX_FILE_SIZE = 10 * 1024 * 1024;

    private final AttachmentRepository attachmentRepository;
    private final NoteRepository noteRepository;
    private final AuditService auditService;
    private final String storageDirectory;

    public AttachmentService(
        AttachmentRepository attachmentRepository,
        NoteRepository noteRepository,
        AuditService auditService,
        @Value("${app.attachments.storage-dir:uploads/attachments}")
        String storageDirectory
    ) {
        this.attachmentRepository = attachmentRepository;
        this.noteRepository = noteRepository;
        this.auditService = auditService;
        this.storageDirectory = storageDirectory;
    }

    @Transactional
    public AttachmentResponse upload(
        UUID userId,
        UUID noteId,
        MultipartFile file
    ) {
        noteRepository
            .findByIdAndUserIdAndDeletedAtIsNull(noteId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Note not found"
            ));

        if (file == null || file.isEmpty()) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Please select a file"
            );
        }

        if (file.getSize() > MAX_FILE_SIZE) {
            throw new ResponseStatusException(
                HttpStatus.PAYLOAD_TOO_LARGE,
                "File size must be 10 MB or less"
            );
        }

        String originalFileName = file.getOriginalFilename();
        if (originalFileName == null || originalFileName.isBlank()) {
            originalFileName = "attachment";
        }

        originalFileName = StringUtils
            .cleanPath(originalFileName)
            .replace("\\", "/");

        int lastSlash = originalFileName.lastIndexOf('/');
        if (lastSlash >= 0) {
            originalFileName = originalFileName.substring(lastSlash + 1);
        }

        String contentType = file.getContentType();
        if (contentType == null || contentType.isBlank()) {
            contentType = "application/octet-stream";
        }

        String storageKey = UUID.randomUUID().toString();
        Path directory = Paths.get(storageDirectory)
            .toAbsolutePath()
            .normalize();
        Path target = directory.resolve(storageKey).normalize();

        try {
            Files.createDirectories(directory);

            if (!target.startsWith(directory)) {
                throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Invalid file path"
                );
            }

            try (InputStream input = file.getInputStream()) {
                Files.copy(input, target);
            }

            Attachment attachment = new Attachment(
                noteId,
                userId,
                originalFileName,
                storageKey,
                contentType,
                file.getSize()
            );

            Attachment savedAttachment =
                attachmentRepository.save(attachment);

            auditService.record(
                userId,
                "ATTACHMENT_UPLOADED",
                "NOTE",
                noteId
            );

            return AttachmentResponse.from(savedAttachment);
        } catch (IOException exception) {
            throw new ResponseStatusException(
                HttpStatus.INTERNAL_SERVER_ERROR,
                "Could not save the attachment"
            );
        }
    }

    @Transactional(readOnly = true)
    public List<AttachmentResponse> getForNote(
        UUID userId,
        UUID noteId
    ) {
        noteRepository
            .findByIdAndUserIdAndDeletedAtIsNull(noteId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Note not found"
            ));

        return attachmentRepository
            .findAllByNoteIdAndUserIdOrderByCreatedAtDesc(noteId, userId)
            .stream()
            .map(AttachmentResponse::from)
            .toList();
    }
}