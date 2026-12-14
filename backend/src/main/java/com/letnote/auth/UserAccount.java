package com.letnote.auth;

import jakarta.persistence.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "user_accounts", uniqueConstraints = @UniqueConstraint(columnNames = "email"))
public class UserAccount {
  @Id
  public UUID id = UUID.randomUUID();

  @Column(nullable = false, length = 160)
  public String email;

  @Column(length = 64)
  public String username;

  @Column(nullable = false)
  public String passwordHash;

  @Column(nullable = false, length = 100)
  public String displayName;

  @Column(nullable = false)
  public Instant createdAt = Instant.now();

  @Column(name = "last_login_at")
  public Instant lastLoginAt;

  /**
   * SHA-256 of the current refresh token; null disables refresh until next login.
   */
  @Column(length = 64)
  public String refreshTokenHash;

  @Column
  public Instant refreshTokenExpiresAt;

  @Column(nullable = false)
  public Instant updatedAt = Instant.now();

  @Column(nullable = false)
  public boolean enabled = true;

  protected UserAccount() {
  }

  public UserAccount(String email, String hash, String name) {
    this.email = email.toLowerCase().trim();
    this.passwordHash = hash;
    this.displayName = name;
  }
}
