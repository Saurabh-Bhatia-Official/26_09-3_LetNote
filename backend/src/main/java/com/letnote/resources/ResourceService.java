package com.letnote.resources;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.ConcurrencyFailureException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/**
 * Core sync engine shared by the REST controller and tests.
 *
 * <p>
 * Every write allocates a per-user sequence number. The number is both the
 * client's pull cursor ({@code GET /sync/changes?sinceSeq=N}) and the record
 * revision, so writes are linearisable per user without relying on wall-clock
 * timestamps.
 */
@Service
public class ResourceService {
  private static final Logger log = LoggerFactory.getLogger(ResourceService.class);
  private static final int MAX_PAYLOAD_BYTES = 1_000_000;
  private static final int MAX_PAGE_SIZE = 500;
  private static final long MAX_STORAGE_BYTES_PER_USER = 256L * 1024 * 1024;

  public static final Map<String, Object> NONE = Map.of();

  public record SaveCommand(String clientId, JsonNode data, Long baseRevision) {
  }

  public record SaveResult(
      String id, String type, String clientId, JsonNode data, long revision,
      long seq, boolean deleted, Instant updatedAt) {
  }

  public record BatchPush(
      List<SaveCommand> upserts, List<String> deletes) {
  }

  public record BatchResult(
      List<SaveResult> saved, List<SaveResult> conflicts, List<String> failed, long serverSeq) {
  }

  public record ChangePage(List<SaveResult> items, long cursor, boolean hasMore) {
  }

  private final SyncResourceRepository repo;
  private final ObjectMapper mapper;
  private final TypeRegistry types;
  /**
   * Runs one unit of work in its own transaction. PostgreSQL aborts the entire
   * transaction after any statement error, so a batch item that fails must not
   * share a transaction with the items around it.
   */
  private final TransactionTemplate isolatedTx;

  public ResourceService(SyncResourceRepository repo, ObjectMapper mapper, TypeRegistry types,
      PlatformTransactionManager transactionManager) {
    this.repo = repo;
    this.mapper = mapper;
    this.types = types;
    this.isolatedTx = new TransactionTemplate(transactionManager);
    this.isolatedTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
  }

  public List<SaveResult> list(UUID owner, String type) {
    return repo.findByOwnerIdAndResourceTypeAndDeletedFalseOrderByUpdatedAtDesc(owner, type)
        .stream().map(this::toResult).toList();
  }

  @Transactional(isolation = Isolation.READ_COMMITTED)
  public SaveResult save(UUID owner, String type, SaveCommand command) {
    return saveInternal(owner, type, command, true);
  }

  /**
   * Applies a batch of upserts and deletes. Deliberately not wrapped in one
   * transaction: each item commits on its own so a rejected row cannot roll
   * back its neighbours (PostgreSQL aborts the whole transaction on error).
   */
  public BatchResult pushAll(UUID owner, String type, BatchPush batch) {
    List<SaveResult> saved = new ArrayList<>();
    List<SaveResult> conflicts = new ArrayList<>();
    List<String> failed = new ArrayList<>();
    if (batch.upserts() != null) {
      for (SaveCommand command : batch.upserts()) {
        try {
          saved.add(isolatedTx.execute(status -> saveInternal(owner, type, command, false)));
        } catch (ResponseStatusException error) {
          if (error.getStatusCode().value() == HttpStatus.CONFLICT.value()) {
            conflicts.add(conflictResult(type, command));
          } else {
            failed.add(command.clientId() == null ? "unknown" : command.clientId());
          }
        } catch (RuntimeException error) {
          log.warn("Batch upsert rejected for {}/{}: {}", type, command.clientId(), error.toString());
          failed.add(command.clientId() == null ? "unknown" : command.clientId());
        }
      }
    }
    if (batch.deletes() != null) {
      for (String clientId : batch.deletes()) {
        try {
          isolatedTx.executeWithoutResult(status -> deleteInternal(owner, type, clientId));
          saved.add(tombstoneResult(type, clientId));
        } catch (ResponseStatusException error) {
          if (error.getStatusCode().value() == HttpStatus.NOT_FOUND.value()) {
            // Already gone (or never existed) locally; report the tombstone so
            // the client can mark the row clean instead of retrying forever.
            saved.add(tombstoneResult(type, clientId));
          } else {
            failed.add(clientId);
          }
        } catch (RuntimeException error) {
          log.warn("Batch delete rejected for {}/{}: {}", type, clientId, error.toString());
          failed.add(clientId);
        }
      }
    }
    return new BatchResult(saved, conflicts, failed, currentSeq(owner));
  }

  @Transactional(isolation = Isolation.READ_COMMITTED)
  public void delete(UUID owner, String type, String clientId) {
    deleteInternal(owner, type, clientId);
  }

  private void deleteInternal(UUID owner, String type, String clientId) {
    validateClientId(clientId);
    SyncResource row = repo.findByOwnerIdAndResourceTypeAndClientId(owner, type, clientId)
        .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Resource not found"));
    if (row.deleted) {
      return;
    }
    long seq = nextSeq(owner);
    row.deleted = true;
    row.revision++;
    row.seq = seq;
    row.payloadJson = "{}";
    row.updatedAt = Instant.now();
    repo.saveAndFlush(row);
  }

  /**
   * Pulls changes after the supplied cursor, ordered by sequence.
   *
   * <p>
   * When a page comes back full the client should immediately call again with
   * the returned {@code cursor} and an empty result with {@code hasMore=false}
   * tells it to stop. The change feed never silently drops rows.
   */
  @Transactional(readOnly = true)
  public ChangePage changes(UUID owner, long sinceSeq, int limit) {
    int size = Math.max(1, Math.min(limit <= 0 ? MAX_PAGE_SIZE : limit, MAX_PAGE_SIZE));
    List<SyncResource> rows = repo.findByOwnerIdAndSeqGreaterThanOrderBySeqAsc(
        owner, Math.max(0, sinceSeq), PageRequest.of(0, size));
    List<SaveResult> items = rows.stream().map(this::toResult).toList();
    long cursor = rows.isEmpty() ? sinceSeq : rows.get(rows.size() - 1).seq;
    return new ChangePage(items, cursor, rows.size() == size);
  }

  /**
   * Full export of every non-deleted record for a user, used for re-hydration.
   */
  @Transactional(readOnly = true)
  public List<SaveResult> exportAll(UUID owner) {
    return repo.findByOwnerIdAndUpdatedAtGreaterThanEqualOrderByUpdatedAtAsc(owner, Instant.EPOCH)
        .stream().filter(row -> !row.deleted).map(this::toResult).toList();
  }

  public long currentSeq(UUID owner) {
    Long seq = repo.currentSequence(owner);
    return seq == null ? 0L : seq;
  }

  private SaveResult saveInternal(UUID owner, String type, SaveCommand command, boolean strict) {
    types.require(type);
    validateClientId(command.clientId());
    if (command.data() == null || !command.data().isObject()) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Resource data must be a JSON object");
    }
    if (serializedSize(command.data()) > MAX_PAYLOAD_BYTES) {
      throw new ResponseStatusException(HttpStatus.PAYLOAD_TOO_LARGE,
          "Resource data exceeds the 1 MB limit");
    }
    SyncResource existing = repo.findByOwnerIdAndResourceTypeAndClientId(
        owner, type, command.clientId()).orElse(null);
    if (existing != null && command.baseRevision() != null
        && !Objects.equals(command.baseRevision(), existing.revision)) {
      throw new ResponseStatusException(HttpStatus.CONFLICT,
          "Revision conflict; fetch latest before retrying");
    }
    if (existing == null) {
      long total = repo.payloadBytesForOwner(owner);
      if (total + serializedSize(command.data()) > MAX_STORAGE_BYTES_PER_USER) {
        throw new ResponseStatusException(HttpStatus.INSUFFICIENT_STORAGE,
            "Account storage limit reached");
      }
    }
    SyncResource row = existing == null ? new SyncResource(owner, type, command.clientId(), "{}") : existing;
    long seq = nextSeq(owner);
    row.payloadJson = writeJson(command.data());
    row.deleted = false;
    row.revision = existing == null ? 1 : existing.revision + 1;
    row.seq = seq;
    row.updatedAt = Instant.now();
    try {
      return toResult(repo.saveAndFlush(row));
    } catch (DataIntegrityViolationException raced) {
      // The stored map is shared with the outer transaction; flush touches it
      // again. Retrying `strict` clients refetch and resubmit with the new base.
      throw new ResponseStatusException(HttpStatus.CONFLICT,
          strict ? "Concurrent write; retry" : "Concurrent write");
    }
  }

  private long nextSeq(UUID owner) {
    // The counter row is created on first use (and by V4/V5 for existing
    // accounts). The UPDATE only reports its row count, and the SELECT that
    // reads the new value cannot regress under concurrent writers because
    // last_seq is monotonic. Retry a bounded number of times in case a
    // concurrent transaction has inserted the row but not yet committed.
    for (int attempt = 0; attempt < 5; attempt++) {
      if (repo.incrementSequence(owner) > 0) {
        return requireSequence(owner);
      }
      // Slow path: no counter row yet. Seed it from the highest stored seq so a
      // missing row can never re-issue a value an existing row already holds.
      // Create it in its own transaction: a lost insert race would otherwise
      // abort the caller's transaction on PostgreSQL.
      Long baseline = repo.maxSeqForOwner(owner);
      if (baseline == null) {
        baseline = repo.currentSequence(owner);
      }
      final long seed = baseline == null ? 0L : baseline;
      try {
        isolatedTx.executeWithoutResult(status -> repo.insertSequence(owner, seed));
      } catch (DataIntegrityViolationException | ConcurrencyFailureException race) {
        log.debug("Sync sequence row created concurrently for {}", owner);
      }
    }
    throw new IllegalStateException("Sequence allocation failed for " + owner);
  }

  private long requireSequence(UUID owner) {
    Long seq = repo.currentSequence(owner);
    if (seq == null) {
      throw new IllegalStateException("Sequence allocation failed for " + owner);
    }
    return seq;
  }

  private SaveResult conflictResult(String type, SaveCommand command) {
    return new SaveResult(null, type, command.clientId(), command.data(),
        0, 0, false, Instant.now());
  }

  private SaveResult tombstoneResult(String type, String clientId) {
    return new SaveResult(null, type, clientId, mapper.createObjectNode(),
        0, 0, true, Instant.now());
  }

  private static void validateClientId(String clientId) {
    if (clientId == null || clientId.isBlank() || clientId.length() > 100) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
          "clientId must contain 1 to 100 characters");
    }
  }

  private int serializedSize(JsonNode node) {
    try {
      return mapper.writeValueAsBytes(node).length;
    } catch (Exception e) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid JSON");
    }
  }

  private String writeJson(JsonNode node) {
    try {
      return mapper.writeValueAsString(node);
    } catch (Exception e) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid JSON");
    }
  }

  private SaveResult toResult(SyncResource row) {
    try {
      JsonNode data = row.deleted ? mapper.createObjectNode() : mapper.readTree(row.payloadJson);
      return new SaveResult(row.id.toString(), row.resourceType, row.clientId, data,
          row.revision, row.seq, row.deleted, row.updatedAt);
    } catch (Exception e) {
      throw new IllegalStateException("Corrupt stored payload for " + row.id, e);
    }
  }
}
