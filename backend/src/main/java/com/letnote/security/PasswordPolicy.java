package com.letnote.security;

import java.util.Set;

/**
 * Password strength policy shared by registration and password changes.
 *
 * <p>
 * The policy is intentionally simple and deterministic so it can be enforced
 * identically on the client and the server: at least ten characters, a letter,
 * and a digit. Passwords are never logged or echoed back in responses.
 */
public final class PasswordPolicy {
  private static final int MIN_LENGTH = 10;
  private static final int MAX_LENGTH = 100;
  private static final Set<String> WEAK_PASSWORDS = Set.of(
      "password123", "password1234", "1234567890", "qwertyuiop", "letnote1234",
      "admin12345", "changeme123", "letnote2024");

  private PasswordPolicy() {
  }

  /** Returns {@code null} when acceptable, otherwise a human readable reason. */
  public static String validate(String password) {
    if (password == null || password.length() < MIN_LENGTH) {
      return "Password must contain at least " + MIN_LENGTH + " characters";
    }
    if (password.length() > MAX_LENGTH) {
      return "Password must contain at most " + MAX_LENGTH + " characters";
    }
    boolean hasLetter = false;
    boolean hasDigit = false;
    for (int i = 0; i < password.length(); i++) {
      char c = password.charAt(i);
      if (Character.isLetter(c)) {
        hasLetter = true;
      } else if (Character.isDigit(c)) {
        hasDigit = true;
      }
    }
    if (!hasLetter || !hasDigit) {
      return "Password must include at least one letter and one digit";
    }
    if (WEAK_PASSWORDS.contains(password.toLowerCase())) {
      return "This password is too common; choose a less predictable one";
    }
    return null;
  }
}
