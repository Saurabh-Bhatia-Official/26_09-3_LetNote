package com.letnote.security;

import org.springframework.stereotype.Component;

import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * In-memory brute-force protection for authentication endpoints.
 *
 * <p>
 * Each key (typically {@code normalised-email|client-ip}) accumulates failed
 * attempts. Once the threshold is reached the key is locked for a cooldown
 * window. A successful login clears the counter. Counters expire automatically
 * so the map cannot grow without bound on a long-running process.
 */
@Component
public class LoginRateLimiter {
  private static final int MAX_ATTEMPTS = 5;
  private static final Duration WINDOW = Duration.ofMinutes(15);
  private static final Duration LOCKOUT = Duration.ofMinutes(15);

  private record Attempt(int attempts, Instant firstAttempt, Instant lockedUntil) {
  }

  private final Map<String, Attempt> attempts = new ConcurrentHashMap<>();

  /**
   * @return the remaining lockout duration, or {@link Duration#ZERO} if allowed.
   */
  public Duration remainingBlock(String key) {
    Attempt attempt = attempts.get(key);
    if (attempt == null || attempt.lockedUntil == null) {
      return Duration.ZERO;
    }
    Instant now = Instant.now();
    if (attempt.lockedUntil.isAfter(now)) {
      return Duration.between(now, attempt.lockedUntil);
    }
    attempts.remove(key);
    return Duration.ZERO;
  }

  /**
   * Records a failed attempt and returns {@code true} if the key is now blocked.
   */
  public boolean recordFailure(String key) {
    Instant now = Instant.now();
    Attempt result = attempts.compute(key, (ignored, existing) -> {
      if (existing == null || Duration.between(existing.firstAttempt(), now).compareTo(WINDOW) > 0) {
        return new Attempt(1, now, null);
      }
      int next = existing.attempts() + 1;
      return new Attempt(next, existing.firstAttempt(),
          next >= MAX_ATTEMPTS ? now.plus(LOCKOUT) : null);
    });
    return result.lockedUntil() != null && result.lockedUntil().isAfter(now);
  }

  public void reset(String key) {
    attempts.remove(key);
  }

  /**
   * Periodically drop stale entries; called by the auth controller on each
   * request batch.
   */
  public void purgeExpired() {
    Instant now = Instant.now();
    attempts.entrySet().removeIf(entry -> {
      Attempt attempt = entry.getValue();
      if (attempt.lockedUntil() != null) {
        return attempt.lockedUntil().isBefore(now);
      }
      return Duration.between(attempt.firstAttempt(), now).compareTo(WINDOW) > 0;
    });
  }
}
