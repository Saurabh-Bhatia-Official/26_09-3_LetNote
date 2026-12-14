package com.letnote;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {
    "letnote.jwt.secret=test-secret-that-is-at-least-32-bytes-long",
    "spring.datasource.url=jdbc:h2:mem:letnote-auth-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1"
})
@AutoConfigureMockMvc
class AuthSecurityTests {
  @Autowired
  MockMvc mvc;
  @Autowired
  ObjectMapper mapper;

  @Test
  void weakPasswordsAreRejected() throws Exception {
    for (String password : new String[] { "short1", "allletters", "1234567890", "password123" }) {
      mvc.perform(post("/api/v1/auth/register")
          .contentType(MediaType.APPLICATION_JSON)
          .content(body("weak-" + password + "@example.com", password)))
          .andExpect(status().isBadRequest());
    }
  }

  @Test
  void duplicateEmailIsRejectedCaseInsensitively() throws Exception {
    mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(body("Case@Example.com", "StrongPass123")))
        .andExpect(status().isCreated());
    mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(body("case@example.com", "StrongPass123")))
        .andExpect(status().isConflict());
  }

  @Test
  void refreshTokenRotatesAndRejectsReuse() throws Exception {
    String auth = mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(body("refresh@example.com", "StrongPass123")))
        .andReturn().getResponse().getContentAsString();
    String refreshToken = mapper.readTree(auth).get("refreshToken").asText();

    String refreshed = mvc.perform(post("/api/v1/auth/refresh")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("refreshToken", refreshToken))))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.accessToken").isNotEmpty())
        .andReturn().getResponse().getContentAsString();
    String rotated = mapper.readTree(refreshed).get("refreshToken").asText();
    org.assertj.core.api.Assertions.assertThat(rotated).isNotEqualTo(refreshToken);

    // The presented token was consumed and must no longer work.
    mvc.perform(post("/api/v1/auth/refresh")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("refreshToken", refreshToken))))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void accessTokenCannotBeUsedAsRefreshToken() throws Exception {
    String auth = mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(body("mix@example.com", "StrongPass123")))
        .andReturn().getResponse().getContentAsString();
    String access = mapper.readTree(auth).get("accessToken").asText();
    mvc.perform(post("/api/v1/auth/refresh")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("refreshToken", access))))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void repeatedFailuresAreRateLimited() throws Exception {
    String email = "limiter@example.com";
    mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(body(email, "StrongPass123")))
        .andExpect(status().isCreated());
    for (int i = 0; i < 5; i++) {
      mvc.perform(post("/api/v1/auth/login")
          .contentType(MediaType.APPLICATION_JSON)
          .content(mapper.writeValueAsString(Map.of("email", email, "password", "WrongPass123"))))
          .andExpect(status().isUnauthorized());
    }
    mvc.perform(post("/api/v1/auth/login")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("email", email, "password", "StrongPass123"))))
        .andExpect(status().isTooManyRequests())
        .andExpect(header().string("Retry-After", "900"));
  }

  @Test
  void usernameRegisterLoginProfileChangePasswordAndLogout() throws Exception {
    String registered = mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of(
            "username", "Alice_Dev",
            "password", "StrongPass123",
            "displayName", "Alice"))))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.username").value("alice_dev"))
        .andExpect(jsonPath("$.email").value("alice_dev@letnote.local"))
        .andExpect(jsonPath("$.lastLoginAt").isNotEmpty())
        .andReturn().getResponse().getContentAsString();
    String firstRefresh = mapper.readTree(registered).get("refreshToken").asText();

    // Duplicate username must conflict case-insensitively.
    mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of(
            "username", "ALICE_DEV",
            "password", "StrongPass123",
            "displayName", "Alice 2"))))
        .andExpect(status().isConflict());

    // Login using bare username works and returns tokens + profile.
    String loggedIn = mvc.perform(post("/api/v1/auth/login")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("username", "alice_dev", "password", "StrongPass123"))))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.accessToken").isNotEmpty())
        .andExpect(jsonPath("$.username").value("alice_dev"))
        .andReturn().getResponse().getContentAsString();
    String access = mapper.readTree(loggedIn).get("accessToken").asText();
    String secondRefresh = mapper.readTree(loggedIn).get("refreshToken").asText();

    // Old refresh token from register is no longer valid after login rotation.
    mvc.perform(post("/api/v1/auth/refresh")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("refreshToken", firstRefresh))))
        .andExpect(status().isUnauthorized());

    mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + access))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.username").value("alice_dev"))
        .andExpect(jsonPath("$.lastLoginAt").isNotEmpty());

    // Change password revokes active refresh token.
    mvc.perform(post("/api/v1/auth/password")
        .header("Authorization", "Bearer " + access)
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of(
            "currentPassword", "StrongPass123",
            "newPassword", "NewStrongPass456"))))
        .andExpect(status().isNoContent());

    mvc.perform(post("/api/v1/auth/refresh")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("refreshToken", secondRefresh))))
        .andExpect(status().isUnauthorized());

    // Login with new password, then logout revokes refresh token.
    String relogin = mvc.perform(post("/api/v1/auth/login")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("username", "alice_dev", "password", "NewStrongPass456"))))
        .andExpect(status().isOk())
        .andReturn().getResponse().getContentAsString();
    String newAccess = mapper.readTree(relogin).get("accessToken").asText();
    String newRefresh = mapper.readTree(relogin).get("refreshToken").asText();

    mvc.perform(post("/api/v1/auth/logout").header("Authorization", "Bearer " + newAccess))
        .andExpect(status().isNoContent());

    mvc.perform(post("/api/v1/auth/refresh")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(Map.of("refreshToken", newRefresh))))
        .andExpect(status().isUnauthorized());
  }

  private String body(String email, String password) throws Exception {
    return mapper.writeValueAsString(Map.of("email", email, "password", password, "displayName", "User"));
  }
}
