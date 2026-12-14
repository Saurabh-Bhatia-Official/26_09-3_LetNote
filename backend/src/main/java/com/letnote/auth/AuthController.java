package com.letnote.auth;

import com.letnote.security.JwtService;
import com.letnote.security.LoginRateLimiter;
import com.letnote.security.PasswordPolicy;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {
  private static final Pattern EMAIL_PATTERN = Pattern.compile("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$");
  private static final Pattern USERNAME_PATTERN = Pattern.compile("^[a-zA-Z0-9_]{3,64}$");

  private final UserAccountRepository users;
  private final PasswordEncoder encoder;
  private final JwtService jwt;
  private final LoginRateLimiter limiter;

  public AuthController(
      UserAccountRepository users,
      PasswordEncoder encoder,
      JwtService jwt,
      LoginRateLimiter limiter) {
    this.users = users;
    this.encoder = encoder;
    this.jwt = jwt;
    this.limiter = limiter;
  }

  public record RegisterRequest(
      @Size(max = 160) String email,
      @Size(max = 64) String username,
      @NotBlank @Size(max = 100) String password,
      @NotBlank @Size(max = 100) String displayName) {
  }

  public record LoginRequest(
      @Size(max = 160) String email,
      @Size(max = 64) String username,
      @NotBlank @Size(max = 100) String password) {
  }

  public record RefreshRequest(@NotBlank @Size(max = 4000) String refreshToken) {
  }

  public record ChangePasswordRequest(
      @NotBlank @Size(max = 100) String currentPassword,
      @NotBlank @Size(max = 100) String newPassword) {
  }

  public record AuthResponse(
      String accessToken,
      String refreshToken,
      String tokenType,
      long expiresIn,
      String userId,
      String email,
      String username,
      String displayName,
      Instant lastLoginAt) {
  }

  public record ProfileResponse(
      String userId,
      String email,
      String username,
      String displayName,
      Instant createdAt,
      Instant lastLoginAt) {
  }

  @PostMapping("/register")
  @ResponseStatus(HttpStatus.CREATED)
  public AuthResponse register(@Valid @RequestBody RegisterRequest request) {
    String policy = PasswordPolicy.validate(request.password());
    if (policy != null) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, policy);
    }
    String rawEmail = trimToNull(request.email());
    String rawUsername = trimToNull(request.username());
    if (rawEmail == null && rawUsername == null) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Email or username is required");
    }

    String normalizedUsername = null;
    if (rawUsername != null) {
      if (!USERNAME_PATTERN.matcher(rawUsername).matches()) {
        throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
            "Username must be 3 to 64 characters using letters, numbers, or underscores");
      }
      normalizedUsername = rawUsername.toLowerCase();
    }

    String normalizedEmail;
    if (rawEmail != null) {
      if (rawEmail.contains("@")) {
        if (!EMAIL_PATTERN.matcher(rawEmail).matches()) {
          throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Enter a valid email address");
        }
        normalizedEmail = rawEmail.toLowerCase();
        if (normalizedUsername == null && normalizedEmail.endsWith("@letnote.local")) {
          String localPart = normalizedEmail.substring(0, normalizedEmail.indexOf('@'));
          if (USERNAME_PATTERN.matcher(localPart).matches()) {
            normalizedUsername = localPart;
          }
        }
      } else {
        if (!USERNAME_PATTERN.matcher(rawEmail).matches()) {
          throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
              "Enter a valid email address or 3-64 character username");
        }
        if (normalizedUsername == null) {
          normalizedUsername = rawEmail.toLowerCase();
        }
        normalizedEmail = normalizedUsername + "@letnote.local";
      }
    } else {
      normalizedEmail = normalizedUsername + "@letnote.local";
    }

    if (users.findByEmailIgnoreCase(normalizedEmail).isPresent()) {
      throw new ResponseStatusException(HttpStatus.CONFLICT, "Email already registered");
    }
    if (normalizedUsername != null && users.findByUsernameIgnoreCase(normalizedUsername).isPresent()) {
      throw new ResponseStatusException(HttpStatus.CONFLICT, "Username already registered");
    }

    UserAccount account = new UserAccount(normalizedEmail, encoder.encode(request.password()),
        request.displayName().trim());
    account.username = normalizedUsername;
    account.lastLoginAt = Instant.now();
    return issueTokens(account);
  }

  @PostMapping("/login")
  public AuthResponse login(
      @Valid @RequestBody LoginRequest request,
      HttpServletRequest http) {
    String identifier = firstNonBlank(request.email(), request.username());
    if (identifier == null) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Email or username is required");
    }
    limiter.purgeExpired();
    String key = rateLimitKey(identifier, http);
    var block = limiter.remainingBlock(key);
    if (!block.isZero()) {
      throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
          "Too many failed sign-in attempts. Try again in " + block.toMinutes() + " minutes.");
    }
    Optional<UserAccount> account = findByIdentifier(identifier);
    if (account.isEmpty() || !account.get().enabled
        || !encoder.matches(request.password(), account.get().passwordHash)) {
      limiter.recordFailure(key);
      throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid credentials");
    }
    limiter.reset(key);
    account.get().lastLoginAt = Instant.now();
    return issueTokens(account.get());
  }

  /**
   * Exchanges a valid refresh token for a new access token and rotates the
   * refresh token. The presented refresh token is invalidated on success.
   */
  @PostMapping("/refresh")
  public AuthResponse refresh(@Valid @RequestBody RefreshRequest request) {
    UUID userId;
    try {
      userId = jwt.refreshSubject(request.refreshToken());
    } catch (Exception e) {
      throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid refresh token");
    }
    UserAccount account = users.findById(userId)
        .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid refresh token"));
    if (!account.enabled
        || account.refreshTokenHash == null
        || account.refreshTokenExpiresAt == null
        || account.refreshTokenExpiresAt.isBefore(Instant.now())
        || !MessageDigest.isEqual(
            account.refreshTokenHash.getBytes(StandardCharsets.UTF_8),
            sha256(request.refreshToken()).getBytes(StandardCharsets.UTF_8))) {
      throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid refresh token");
    }
    return issueTokens(account);
  }

  @PostMapping("/logout")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void logout(Authentication authentication) {
    UUID userId = UUID.fromString(authentication.getName());
    users.findById(userId).ifPresent(account -> {
      account.refreshTokenHash = null;
      account.refreshTokenExpiresAt = null;
      account.updatedAt = Instant.now();
      users.save(account);
    });
  }

  @PostMapping("/password")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void changePassword(
      Authentication authentication,
      @Valid @RequestBody ChangePasswordRequest request) {
    String policy = PasswordPolicy.validate(request.newPassword());
    if (policy != null) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, policy);
    }
    UUID userId = UUID.fromString(authentication.getName());
    UserAccount account = users.findById(userId)
        .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED));
    if (!encoder.matches(request.currentPassword(), account.passwordHash)) {
      throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Current password is incorrect");
    }
    account.passwordHash = encoder.encode(request.newPassword());
    account.refreshTokenHash = null;
    account.refreshTokenExpiresAt = null;
    account.updatedAt = Instant.now();
    users.save(account);
  }

  @GetMapping("/me")
  public ProfileResponse me(Authentication authentication) {
    UUID userId = UUID.fromString(authentication.getName());
    UserAccount account = users.findById(userId)
        .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED));
    return new ProfileResponse(
        account.id.toString(),
        account.email,
        account.username,
        account.displayName,
        account.createdAt,
        account.lastLoginAt);
  }

  private Optional<UserAccount> findByIdentifier(String identifier) {
    String clean = identifier.trim();
    if (clean.contains("@")) {
      Optional<UserAccount> byEmail = users.findByEmailIgnoreCase(clean);
      if (byEmail.isPresent()) {
        return byEmail;
      }
      String lower = clean.toLowerCase();
      if (lower.endsWith("@letnote.local")) {
        String localPart = lower.substring(0, lower.indexOf('@'));
        return users.findByUsernameIgnoreCase(localPart);
      }
      return Optional.empty();
    }
    Optional<UserAccount> byUsername = users.findByUsernameIgnoreCase(clean);
    if (byUsername.isPresent()) {
      return byUsername;
    }
    return users.findByEmailIgnoreCase(clean.toLowerCase() + "@letnote.local");
  }

  private AuthResponse issueTokens(UserAccount account) {
    String refreshTokenId = UUID.randomUUID().toString();
    String refreshToken = jwt.issueRefreshToken(account.id, refreshTokenId);
    account.refreshTokenHash = sha256(refreshToken);
    account.refreshTokenExpiresAt = Instant.now().plusMillis(jwt.refreshTtlMs());
    account.updatedAt = Instant.now();
    users.save(account);
    return new AuthResponse(
        jwt.issueAccessToken(account.id, account.email),
        refreshToken,
        "Bearer",
        jwt.ttlMs() / 1000,
        account.id.toString(),
        account.email,
        account.username,
        account.displayName,
        account.lastLoginAt);
  }

  private static String trimToNull(String value) {
    if (value == null) {
      return null;
    }
    String trimmed = value.trim();
    return trimmed.isEmpty() ? null : trimmed;
  }

  private static String firstNonBlank(String primary, String secondary) {
    String first = trimToNull(primary);
    return first != null ? first : trimToNull(secondary);
  }

  private static String rateLimitKey(String email, HttpServletRequest request) {
    String ip = request.getHeader("X-Forwarded-For");
    if (ip == null || ip.isBlank()) {
      ip = request.getRemoteAddr();
    } else {
      ip = ip.split(",")[0].trim();
    }
    return email.toLowerCase().trim() + "|" + ip;
  }

  private static String sha256(String value) {
    try {
      var digest = MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(digest);
    } catch (Exception e) {
      throw new IllegalStateException(e);
    }
  }
}
