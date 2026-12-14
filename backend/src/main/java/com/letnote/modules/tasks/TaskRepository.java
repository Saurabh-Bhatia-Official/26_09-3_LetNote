package com.letnote.modules.tasks;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * Every finder is scoped by owner so one user can never read another's rows.
 */
public interface TaskRepository extends JpaRepository<Task, UUID> {

  List<Task> findByOwnerIdOrderByDoneAscDueDateAscCreatedAtDesc(UUID ownerId);

  Optional<Task> findByIdAndOwnerId(UUID id, UUID ownerId);

  List<Task> findByOwnerIdAndParentTaskId(UUID ownerId, UUID parentTaskId);

  boolean existsByOwnerIdAndParentTaskId(UUID ownerId, UUID parentTaskId);

  @Modifying
  @Query("delete from Task t where t.ownerId = :owner and t.parentTaskId = :parent")
  int deleteByOwnerIdAndParentTaskId(@Param("owner") UUID owner, @Param("parent") UUID parentTaskId);

  @Query("select count(t) from Task t where t.ownerId = :owner")
  long countByOwner(@Param("owner") UUID owner);
}
