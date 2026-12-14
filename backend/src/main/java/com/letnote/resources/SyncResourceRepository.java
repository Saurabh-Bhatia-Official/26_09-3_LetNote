package com.letnote.resources;

import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SyncResourceRepository extends JpaRepository<SyncResource, UUID> {

    List<SyncResource> findByOwnerIdAndResourceTypeAndDeletedFalseOrderByUpdatedAtDesc(
            UUID owner, String type);

    Optional<SyncResource> findByOwnerIdAndResourceTypeAndClientId(
            UUID owner, String type, String clientId);

    /** All changes (including tombstones) after a per-user sequence cursor. */
    List<SyncResource> findByOwnerIdAndSeqGreaterThanOrderBySeqAsc(
            UUID owner, long seq, Pageable pageable);

    List<SyncResource> findByOwnerIdAndUpdatedAtGreaterThanEqualOrderByUpdatedAtAsc(
            UUID owner, Instant since);

    /** Highest sequence currently allocated for a user, or null when none exist. */
    @Query("select max(r.seq) from SyncResource r where r.ownerId = :owner")
    Long maxSeqForOwner(@Param("owner") UUID owner);

    /**
     * Allocates the next sequence for an owner by incrementing its counter row.
     * Returns 1 when a row was updated (the caller then reads the new value), 0
     * when the owner has no counter row yet.
     *
     * <p>
     * Deliberately not {@code UPDATE ... RETURNING}: that is a PostgreSQL
     * extension and H2 (used by the test suite) rejects it. The increment itself
     * is atomic under row locking, so concurrent writers can never observe the
     * same value; the read that follows cannot regress because the counter is
     * monotonic.
     */
    @Modifying
    @Query(value = "update sync_sequences set last_seq = last_seq + 1 where owner_id = :owner",
            nativeQuery = true)
    int incrementSequence(@Param("owner") UUID owner);

    /**
     * Creates the counter row for an owner at the supplied baseline. The caller
     * supplies the current MAX(seq) so a missing row cannot re-issue a value that
     * stored rows already hold.
     */
    @Modifying
    @Query(value = "insert into sync_sequences (owner_id, last_seq) values (:owner, :initial)",
            nativeQuery = true)
    void insertSequence(@Param("owner") UUID owner, @Param("initial") long initial);

    @Query(value = "select last_seq from sync_sequences where owner_id = :owner", nativeQuery = true)
    Long currentSequence(@Param("owner") UUID owner);

    long countByOwnerIdAndResourceType(UUID owner, String type);

    @Query("select coalesce(sum(length(r.payloadJson)), 0) from SyncResource r where r.ownerId = :owner")
    long payloadBytesForOwner(@Param("owner") UUID owner);
}
