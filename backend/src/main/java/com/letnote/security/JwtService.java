package com.letnote.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.UUID;

@Service
public class JwtService {
  private static final String TOKEN_TYPE = "typ";
  private static final String ACCESS = "access";
  private static final String REFRESH = "refresh";

  private final SecretKey key;
  private final long ttl;

  public JwtService(
      @Value("${letnote.jwt.secret}") String secret,
      @Value("${letnote.jwt.ttl-ms:86400000}") long ttl) {
    if (secret == null || secret.getBytes(StandardCharsets.UTF_8).length < 32) {
      throw new IllegalStateException("LETNOTE_JWT_SECRET must contain at least 32 bytes");
    }
    this.key = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
    this.ttl = ttl;
  }

  public String issueAccessToken(UUID userId, String email) {
    Instant now = Instant.now();
    return Jwts.builder()
        .subject(userId.toString())
        .claim("email", email)
        .claim(TOKEN_TYPE, ACCESS)
        .issuedAt(Date.from(now))
        .expiration(Date.from(now.plusMillis(ttl)))
        .signWith(key)
        .compact();
  }

  public String issueRefreshToken(UUID userId, String tokenId) {
    Instant now = Instant.now();
    return Jwts.builder()
        .subject(userId.toString())
        .id(tokenId)
        .claim(TOKEN_TYPE, REFRESH)
        .issuedAt(Date.from(now))
        .expiration(Date.from(now.plusMillis(refreshTtlMs())))
        .signWith(key)
        .compact();
  }

  public long ttlMs() {
    return ttl;
  }

  public long refreshTtlMs() {
    return Math.max(ttl * 7, 86_400_000L);
  }

  /**
   * Validates an access token and returns its subject (never accepts refresh
   * tokens).
   */
  public UUID subject(String token) {
    Claims claims = parse(token);
    String type = claims.get(TOKEN_TYPE, String.class);
    if (type != null && !ACCESS.equals(type)) {
      throw new IllegalArgumentException("Not an access token");
    }
    return UUID.fromString(claims.getSubject());
  }

  public void validateRefreshToken(String token) {
    Claims claims = parse(token);
    if (!REFRESH.equals(claims.get(TOKEN_TYPE, String.class))) {
      throw new IllegalArgumentException("Not a refresh token");
    }
  }

  /** Returns the owning user id of a valid refresh token; throws otherwise. */
  public UUID refreshSubject(String token) {
    Claims claims = parse(token);
    if (!REFRESH.equals(claims.get(TOKEN_TYPE, String.class))) {
      throw new IllegalArgumentException("Not a refresh token");
    }
    return UUID.fromString(claims.getSubject());
  }

  private Claims parse(String token) {
    return Jwts.parser().verifyWith(key).build().parseSignedClaims(token).getPayload();
  }
}
