package com.letnote.service;

import com.letnote.dto.folder.CreateFolderRequest;
import com.letnote.dto.folder.FolderResponse;
import com.letnote.dto.folder.UpdateFolderRequest;
import com.letnote.model.Folder;
import com.letnote.repository.FolderRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class FolderService {

    private static final int MAX_DEPTH = 10;

    private final FolderRepository folderRepository;
    private final AuditService auditService;

    public FolderService(
        FolderRepository folderRepository,
        AuditService auditService
    ) {
        this.folderRepository = folderRepository;
        this.auditService = auditService;
    }

    @Transactional
    public FolderResponse create(UUID userId, CreateFolderRequest request) {
        validateParent(
            userId,
            null,
            request.parentFolderId(),
            request.isGroup()
        );

        Folder folder = new Folder(
            userId,
            request.parentFolderId(),
            request.name().trim(),
            request.isGroup(),
            request.sortOrder()
        );

        Folder savedFolder = folderRepository.save(folder);

        auditService.record(
            userId,
            "FOLDER_CREATED",
            "FOLDER",
            savedFolder.getId()
        );

        return FolderResponse.from(savedFolder);
    }

    @Transactional(readOnly = true)
    public List<FolderResponse> getAll(UUID userId) {
        return folderRepository
            .findAllByUserIdOrderBySortOrderAscNameAsc(userId)
            .stream()
            .map(FolderResponse::from)
            .toList();
    }

    @Transactional(readOnly = true)
    public FolderResponse getOne(UUID userId, UUID folderId) {
        return FolderResponse.from(findOwnedFolder(userId, folderId));
    }

    @Transactional
    public FolderResponse update(
        UUID userId,
        UUID folderId,
        UpdateFolderRequest request
    ) {
        Folder folder = findOwnedFolder(userId, folderId);

        validateParent(
            userId,
            folderId,
            request.parentFolderId(),
            request.isGroup()
        );

        folder.update(
            request.parentFolderId(),
            request.name().trim(),
            request.isGroup(),
            request.sortOrder()
        );

        Folder savedFolder = folderRepository.save(folder);

        auditService.record(
            userId,
            "FOLDER_UPDATED",
            "FOLDER",
            savedFolder.getId()
        );

        return FolderResponse.from(savedFolder);
    }

    @Transactional
    public void delete(UUID userId, UUID folderId) {
        Folder folder = findOwnedFolder(userId, folderId);
        folderRepository.delete(folder);

        auditService.record(
            userId,
            "FOLDER_DELETED",
            "FOLDER",
            folderId
        );
    }

    private Folder findOwnedFolder(UUID userId, UUID folderId) {
        return folderRepository
            .findByIdAndUserId(folderId, userId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Folder not found"
            ));
    }

    private void validateParent(
        UUID userId,
        UUID movingFolderId,
        UUID parentFolderId,
        boolean isGroup
    ) {
        if (isGroup && parentFolderId != null) {
            throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "A group must be a top-level folder"
            );
        }

        if (parentFolderId == null) {
            return;
        }

        Folder current = findOwnedFolder(userId, parentFolderId);
        int depth = 1;

        while (true) {
            if (movingFolderId != null
                    && current.getId().equals(movingFolderId)) {
                throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "A folder cannot be placed inside itself or its child"
                );
            }

            if (current.getParentFolderId() == null) {
                break;
            }

            current = findOwnedFolder(userId, current.getParentFolderId());
            depth++;

            if (depth >= MAX_DEPTH) {
                throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Folder nesting cannot exceed 10 levels"
                );
            }
        }
    }
}