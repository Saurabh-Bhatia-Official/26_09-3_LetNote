package com.letnote;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.DockerClientFactory;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assumptions.assumeTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Runs the full application against a <em>real</em> PostgreSQL server, so the
 * PostgreSQL-only parts of the schema and sync engine are exercised for real
 * instead of through H2's PostgreSQL compatibility mode.
 *
 * <p>
 * This covers exactly what H2 cannot: Flyway applying V1..V5 on PostgreSQL,
 * the {@code UPDATE sync_sequences ...} cursor allocation, and the dropped
 * {@code uq_sync_owner_seq} unique index that previously made a second write
 * for an owner fail. It is the regression test for that bug.
 *
 * <p>
 * The class is skipped (not failed) when no Docker daemon is reachable, so the
 * default build stays runnable on machines without Docker. CI provides Docker.
 */
@Testcontainers(disabledWithoutDocker = true)
@SpringBootTest(properties = {
    "letnote.jwt.secret=test-secret-that-is-at-least-32-bytes-long",
    "spring.jpa.hibernate.ddl-auto=validate"
})
@AutoConfigureMockMvc
class PostgresIntegrationTests {
  @Container
  static final PostgreSQLContainer<?> POSTGRES =
      new PostgreSQLContainer<>("postgres:16-alpine");

  @DynamicPropertySource
  static void datasource(DynamicPropertyRegistry registry) {
    registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registry.add("spring.datasource.username", POSTGRES::getUsername);
    registry.add("spring.datasource.password", POSTGRES::getPassword);
    registry.add("spring.datasource.driver-class-name", () -> "org.postgresql.Driver");
  }

  @Autowired
  MockMvc mvc;
  @Autowired
  ObjectMapper mapper;

  /** Fresh database is only meaningful if Docker actually works here. */
  @Test
  void migrationsProduceAValidatedSchema() throws Exception {
    assumeTrue(DockerClientFactory.instance().isDockerAvailable(),
        "Docker is not available; skipping PostgreSQL integration test");
    // The context itself is the assertion: startup runs Flyway V1..V5 and then
    // Hibernate `validate` against the migrated schema. A missing or mismatched
    // column fails the context and every test in this class.
    mvc.perform(get("/actuator/health")).andExpect(status().isOk());
  }

  /**
   * Regression test for the unique-index bug: an owner who already has one row
   * must be able to write a second one. Before V5 this failed with a
   * duplicate-key error on (owner_id, seq).
   */
  @Test
  void ownerCanWriteManyRowsAcrossReloads() throws Exception {
    assumeTrue(DockerClientFactory.instance().isDockerAvailable(),
        "Docker is not available; skipping PostgreSQL integration test");
    String token = token("pg-multi@example.com");

    save(token, "notes", "n1", Map.of("title", "First"));
    save(token, "notes", "n2", Map.of("title", "Second"));
    save(token, "notes", "n3", Map.of("title", "Third"));

    mvc.perform(get("/api/v1/notes").header("Authorization", "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(3));

    // The per-user cursor must be strictly increasing and unique.
    JsonNode page = changes(token, 0);
    org.assertj.core.api.Assertions.assertThat(page.get("items")).hasSize(3);
    org.assertj.core.api.Assertions.assertThat(page.get("cursor").asLong()).isEqualTo(3L);
  }

  @Test
  void batchPushAndTombstonesWorkOnPostgres() throws Exception {
    assumeTrue(DockerClientFactory.instance().isDockerAvailable(),
        "Docker is not available; skipping PostgreSQL integration test");
    String token = token("pg-batch@example.com");
    save(token, "tags", "keep", Map.of("name", "Keep"));
    save(token, "tags", "remove", Map.of("name", "Remove"));

    String batch = mapper.writeValueAsString(Map.of(
        "upserts", List.of(Map.of("clientId", "new", "data", Map.of("name", "New"))),
        "deletes", List.of("remove")));
    mvc.perform(post("/api/v1/tags/batch")
            .header("Authorization", "Bearer " + token)
            .contentType(MediaType.APPLICATION_JSON)
            .content(batch))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.saved.length()").value(2));

    mvc.perform(get("/api/v1/tags").header("Authorization", "Bearer " + token))
        .andExpect(jsonPath("$.length()").value(2));
  }

  @Test
  void taskCascadeDeleteWorksOnPostgres() throws Exception {
    assumeTrue(DockerClientFactory.instance().isDockerAvailable(),
        "Docker is not available; skipping PostgreSQL integration test");
    String token = token("pg-tasks@example.com");
    String parent = mapper.readTree(mvc.perform(post("/api/v1/tasks")
            .header("Authorization", "Bearer " + token)
            .contentType(MediaType.APPLICATION_JSON)
            .content(mapper.writeValueAsString(Map.of("title", "Parent"))))
        .andExpect(status().isCreated())
        .andReturn().getResponse().getContentAsString()).get("id").asText();

    String child = mapper.readTree(mvc.perform(post("/api/v1/tasks")
            .header("Authorization", "Bearer " + token)
            .contentType(MediaType.APPLICATION_JSON)
            .content(mapper.writeValueAsString(Map.of("title", "Child", "parentId", parent))))
        .andExpect(status().isCreated())
        .andReturn().getResponse().getContentAsString()).get("id").asText();

    mvc.perform(delete("/api/v1/tasks/" + parent).header("Authorization", "Bearer " + token))
        .andExpect(status().isNoContent());
    mvc.perform(get("/api/v1/tasks/" + child).header("Authorization", "Bearer " + token))
        .andExpect(status().isNotFound());
  }

  private void save(String token, String type, String clientId, Map<String, Object> data)
      throws Exception {
    mvc.perform(put("/api/v1/" + type)
            .header("Authorization", "Bearer " + token)
            .contentType(MediaType.APPLICATION_JSON)
            .content(mapper.writeValueAsString(Map.of("clientId", clientId, "data", data))))
        .andExpect(status().isOk());
  }

  private JsonNode changes(String token, long sinceSeq) throws Exception {
    String body = mvc.perform(get("/api/v1/sync/changes")
            .header("Authorization", "Bearer " + token)
            .param("sinceSeq", Long.toString(sinceSeq)))
        .andExpect(status().isOk())
        .andReturn().getResponse().getContentAsString();
    return mapper.readTree(body);
  }

  private String token(String email) throws Exception {
    String auth = mvc.perform(post("/api/v1/auth/register")
            .contentType(MediaType.APPLICATION_JSON)
            .content(mapper.writeValueAsString(Map.of(
                "email", email, "password", "StrongPass123", "displayName", "User"))))
        .andExpect(status().isCreated())
        .andReturn().getResponse().getContentAsString();
    return mapper.readTree(auth).get("accessToken").asText();
  }
}
