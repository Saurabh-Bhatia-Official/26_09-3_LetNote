package com.letnote.repository;

import com.letnote.sync.SyncChange;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SyncChangeRepository
    extends JpaRepository<SyncChange, Long> {

    boolean existsByUserIdAndDeviceIdAndOperationId(
        UUID userId,
        UUID deviceId,
        UUID operationId
    );

    List<SyncChange> findTop501ByUserIdAndIdGreaterThanOrderByIdAsc(
        UUID userId,
        Long cursor
    );

    Optional<SyncChange> findFirstByUserIdOrderByIdDesc(UUID userId);
}