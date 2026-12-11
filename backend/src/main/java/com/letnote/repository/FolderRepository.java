package com.letnote.repository;

import com.letnote.model.Folder;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FolderRepository extends JpaRepository<Folder, UUID> {

    List<Folder> findAllByUserIdOrderBySortOrderAscNameAsc(UUID userId);

    Optional<Folder> findByIdAndUserId(UUID id, UUID userId);
}