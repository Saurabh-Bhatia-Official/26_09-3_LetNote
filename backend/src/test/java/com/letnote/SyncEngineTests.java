package com.letnote;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {
        "letnote.jwt.secret=test-secret-that-is-at-least-32-bytes-long",
        "spring.datasource.url=jdbc:h2:mem:letnote-sync-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1"
})
@AutoConfigureMockMvc
class SyncEngineTests {
    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper mapper;

    @Test
    void sequenceIncreasesPerUserAndCursorReturnsOnlyNewerRows() throws Exception {
        String token = token("cursor@example.com");
        save(token, "notes", "n1", Map.of("title", "First"));
        save(token, "notes", "n2", Map.of("title", "Second"));

        JsonNode page = changes(token);
        org.assertj.core.api.Assertions.assertThat(page.get("items")).hasSize(2);
        long cursor = page.get("cursor").asLong();
        org.assertj.core.api.Assertions.assertThat(cursor).isEqualTo(2L);

        save(token, "notes", "n3", Map.of("title", "Third"));
        JsonNode next = changes(token, cursor);
        org.assertj.core.api.Assertions.assertThat(next.get("items")).hasSize(1);
        org.assertj.core.api.Assertions.assertThat(next.get("items").get(0).get("clientId").asText())
                .isEqualTo("n3");
        org.assertj.core.api.Assertions.assertThat(next.get("cursor").asLong()).isEqualTo(3L);
    }

    @Test
    void tombstoneProducesChangesEntryAndListIsEmpty() throws Exception {
        String token = token("tombstone@example.com");
        save(token, "notes", "t1", Map.of("title", "Do it"));
        long cursor = changes(token).get("cursor").asLong();

        mvc.perform(delete("/api/v1/notes/t1").header("Authorization", "Bearer " + token))
                .andExpect(status().isNoContent());

        JsonNode page = changes(token, cursor);
        org.assertj.core.api.Assertions.assertThat(page.get("items")).hasSize(1);
        org.assertj.core.api.Assertions.assertThat(page.get("items").get(0).get("deleted").asBoolean())
                .isTrue();

        // Soft-deleted rows are excluded from list responses.
        mvc.perform(get("/api/v1/notes").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isEmpty());

        // Tombstones survive and are resendable: deleting again is a no-op.
        mvc.perform(delete("/api/v1/notes/t1").header("Authorization", "Bearer " + token))
                .andExpect(status().isNoContent());
    }

    @Test
    void deleteOfUnknownResourceIsNotFound() throws Exception {
        String token = token("unknown-delete@example.com");
        mvc.perform(delete("/api/v1/notes/does-not-exist").header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound());
    }

    @Test
    void tasksIsNotAGenericResourceType() throws Exception {
        // /api/v1/tasks belongs to the structured task domain; the generic store
        // must not accept it (a client id such as "t1" would 400 as a UUID).
        String token = token("tasks-shadow@example.com");
        mvc.perform(put("/api/v1/tasks")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of(
                        "clientId", "t1", "data", Map.of("title", "Do it")))))
                .andExpect(status().isMethodNotAllowed());
    }

    @Test
    void staleBaseRevisionConflictsButBatchKeepsProcessing() throws Exception {
        String token = token("conflict@example.com");
        save(token, "pages", "p1", Map.of("title", "v1"));

        mvc.perform(put("/api/v1/pages")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of(
                        "clientId", "p1",
                        "data", Map.of("title", "stale"),
                        "baseRevision", 99))))
                .andExpect(status().isConflict());

        String batch = mapper.writeValueAsString(Map.of(
                "upserts", List.of(
                        Map.of("clientId", "p2", "data", Map.of("title", "ok")),
                        Map.of("clientId", "p1", "data", Map.of("title", "stale"), "baseRevision", 42)),
                "deletes", List.of()));
        mvc.perform(post("/api/v1/pages/batch")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(batch))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.saved.length()").value(1))
                .andExpect(jsonPath("$.conflicts.length()").value(1))
                .andExpect(jsonPath("$.serverSeq").isNumber());
    }

    @Test
    void batchPushAppliesUpsertsAndDeletes() throws Exception {
        String token = token("batch@example.com");
        save(token, "tags", "keep", Map.of("name", "Keep"));
        save(token, "tags", "remove", Map.of("name", "Remove"));

        String batch = mapper.writeValueAsString(Map.of(
                "upserts", List.of(
                        Map.of("clientId", "keep", "data", Map.of("name", "Kept"), "baseRevision", 1),
                        Map.of("clientId", "new", "data", Map.of("name", "New"))),
                "deletes", List.of("remove")));
        mvc.perform(post("/api/v1/tags/batch")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(batch))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.saved.length()").value(3));

        mvc.perform(get("/api/v1/tags").header("Authorization", "Bearer " + token))
                .andExpect(jsonPath("$.length()").value(2));
    }

    @Test
    void usersCannotSeeEachOthersResources() throws Exception {
        String alice = token("alice@example.com");
        String bob = token("bob@example.com");
        save(alice, "notes", "secret", Map.of("title", "Alice only"));

        mvc.perform(get("/api/v1/notes").header("Authorization", "Bearer " + bob))
                .andExpect(jsonPath("$").isEmpty());
        mvc.perform(delete("/api/v1/notes/secret").header("Authorization", "Bearer " + bob))
                .andExpect(status().isNotFound());
        JsonNode bobChanges = changes(bob);
        org.assertj.core.api.Assertions.assertThat(bobChanges.get("items")).isEmpty();
        // Bob's sequence space is independent from Alice's.
        org.assertj.core.api.Assertions.assertThat(bobChanges.get("cursor").asLong()).isZero();
    }

    @Test
    void oversizePayloadIsRejected() throws Exception {
        String token = token("large@example.com");
        String big = "x".repeat(1_000_100);
        mvc.perform(put("/api/v1/notes")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of(
                        "clientId", "big", "data", Map.of("body", big)))))
                .andExpect(status().isPayloadTooLarge());
    }

    @Test
    void exportReturnsOnlyLiveRecords() throws Exception {
        String token = token("export@example.com");
        save(token, "goals", "g1", Map.of("title", "Keep"));
        save(token, "goals", "g2", Map.of("title", "Drop"));
        mvc.perform(delete("/api/v1/goals/g2").header("Authorization", "Bearer " + token));

        mvc.perform(get("/api/v1/sync/export").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].clientId").value("g1"));
    }

    private void save(String token, String type, String clientId, Map<String, Object> data)
            throws Exception {
        mvc.perform(put("/api/v1/" + type)
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of("clientId", clientId, "data", data))))
                .andExpect(status().isOk());
    }

    private JsonNode changes(String token) throws Exception {
        return changes(token, null);
    }

    private JsonNode changes(String token, Long sinceSeq) throws Exception {
        var request = get("/api/v1/sync/changes").header("Authorization", "Bearer " + token);
        if (sinceSeq != null) {
            request = request.param("sinceSeq", sinceSeq.toString());
        }
        String body = mvc.perform(request).andExpect(status().isOk())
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
