package com.letnote.controller;

import com.letnote.dto.folder.CreateFolderRequest;
import com.letnote.dto.folder.FolderResponse;
import com.letnote.dto.folder.UpdateFolderRequest;
import com.letnote.service.FolderService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/folders")
public class FolderController {

    private final FolderService folderService;

    public FolderController(FolderService folderService) {
        this.folderService = folderService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public FolderResponse create(
        @AuthenticationPrincipal UUID userId,
        @Valid @RequestBody CreateFolderRequest request
    ) {
        return folderService.create(userId, request);
    }

    @GetMapping
    public List<FolderResponse> getAll(
        @AuthenticationPrincipal UUID userId
    ) {
        return folderService.getAll(userId);
    }

    @GetMapping("/{folderId}")
    public FolderResponse getOne(
        @AuthenticationPrincipal UUID userId,
        @PathVariable("folderId") UUID folderId
    ) {
        return folderService.getOne(userId, folderId);
    }

    @PutMapping("/{folderId}")
    public FolderResponse update(
        @AuthenticationPrincipal UUID userId,
        @PathVariable("folderId") UUID folderId,
        @Valid @RequestBody UpdateFolderRequest request
    ) {
        return folderService.update(userId, folderId, request);
    }

    @DeleteMapping("/{folderId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(
        @AuthenticationPrincipal UUID userId,
        @PathVariable("folderId") UUID folderId
    ) {
        folderService.delete(userId, folderId);
    }
}