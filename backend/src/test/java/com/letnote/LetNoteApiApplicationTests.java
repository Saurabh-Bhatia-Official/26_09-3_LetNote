package com.letnote;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {
    "letnote.jwt.secret=test-secret-that-is-at-least-32-bytes-long",
    "spring.datasource.url=jdbc:h2:mem:letnote-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1"
})
@AutoConfigureMockMvc
class LetNoteApiApplicationTests {
  @Autowired
  MockMvc mvc;
  @Autowired
  ObjectMapper mapper;

  @Test
  void registrationAndUserScopedResourceRoundTrip() throws Exception {
    String registration = register("api-test@example.com", "correct-horse-battery-1", "API Test");
    JsonNode auth = mapper.readTree(registration);
    String token = auth.get("accessToken").asText();
    org.assertj.core.api.Assertions.assertThat(auth.get("refreshToken").asText()).isNotBlank();
    org.assertj.core.api.Assertions.assertThat(auth.get("userId").asText()).isNotBlank();

    mvc.perform(put("/api/v1/workspaces")
        .header("Authorization", "Bearer " + token)
        .contentType(MediaType.APPLICATION_JSON)
        .content("{\"clientId\":\"workspace-local-1\",\"data\":{\"name\":\"Personal\",\"kind\":\"personal\"}}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.clientId").value("workspace-local-1"))
        .andExpect(jsonPath("$.data.name").value("Personal"))
        .andExpect(jsonPath("$.revision").value(1))
        .andExpect(jsonPath("$.seq").value(1));

    mvc.perform(get("/api/v1/workspaces")
        .header("Authorization", "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$[0].data.name").value("Personal"));
  }

  @Test
  void privateResourcesRequireAuthentication() throws Exception {
    mvc.perform(get("/api/v1/pages")).andExpect(status().isUnauthorized());
    mvc.perform(get("/api/v1/sync/changes")).andExpect(status().isUnauthorized());
  }

  @Test
  void rejectsUnknownResourceTypes() throws Exception {
    String token = tokenFor("types-test@example.com");
    mvc.perform(get("/api/v1/not-a-real-type")
        .header("Authorization", "Bearer " + token))
        .andExpect(status().isNotFound());
  }

  @Test
  void profileAndCapabilitiesAreExposed() throws Exception {
    String token = tokenFor("profile-test@example.com");
    mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.email").value("profile-test@example.com"));
    mvc.perform(get("/api/v1/meta").header("Authorization", "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.syncProtocol").value("seq-cursor-v1"))
        .andExpect(jsonPath("$.batchPush").value(true));
  }

  @Test
  void securityHeadersArePresent() throws Exception {
    mvc.perform(get("/api/v1/auth/me"))
        .andExpect(header().string("X-Content-Type-Options", "nosniff"))
        .andExpect(header().string("X-Frame-Options", "DENY"))
        .andExpect(header().string("Referrer-Policy", "no-referrer"));
  }

  private String register(String email, String password, String name) throws Exception {
    return mvc.perform(post("/api/v1/auth/register")
        .contentType(MediaType.APPLICATION_JSON)
        .content(mapper.writeValueAsString(
            java.util.Map.of("email", email, "password", password, "displayName", name))))
        .andExpect(status().isCreated())
        .andReturn().getResponse().getContentAsString();
  }

  private String tokenFor(String email) throws Exception {
    return mapper.readTree(register(email, "StrongPass123", "User"))
        .get("accessToken").asText();
  }
}
