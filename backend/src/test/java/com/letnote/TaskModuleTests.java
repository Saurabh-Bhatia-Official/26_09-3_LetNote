package com.letnote;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Exercises the structured task domain API: per-owner isolation, validation,
 * subtask completion roll-up, cascade delete, and one-level subtask nesting.
 */
@SpringBootTest(properties = {
        "letnote.jwt.secret=test-secret-that-is-at-least-32-bytes-long",
        "spring.datasource.url=jdbc:h2:mem:letnote-tasks-test;MODE=PostgreSQL;DB_CLOSE_DELAY=-1"
})
@AutoConfigureMockMvc
class TaskModuleTests {
    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper mapper;

    @Test
    void createAndListTasksReturnsOnlyOwnTasks() throws Exception {
        String alice = token("tasks-alice@example.com");
        String bob = token("tasks-bob@example.com");

        JsonNode created = create(alice, Map.of("title", "Write report", "priority", 2));
        String id = created.get("id").asText();

        mvc.perform(get("/api/v1/tasks/" + id).header("Authorization", "Bearer " + alice))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Write report"))
                .andExpect(jsonPath("$.priority").value(2));

        mvc.perform(get("/api/v1/tasks").header("Authorization", "Bearer " + alice))
                .andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/tasks").header("Authorization", "Bearer " + bob))
                .andExpect(jsonPath("$.length()").value(0));

        // Bob cannot read or delete Alice's task by id.
        mvc.perform(get("/api/v1/tasks/" + id).header("Authorization", "Bearer " + bob))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/v1/tasks/" + id).header("Authorization", "Bearer " + bob))
                .andExpect(status().isNotFound());
    }

    @Test
    void blankTitleAndOutOfRangePriorityAreRejected() throws Exception {
        String token = token("tasks-validate@example.com");
        mvc.perform(post("/api/v1/tasks")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of("title", "   "))))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/tasks")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of("title", "Ok", "priority", 9))))
                .andExpect(status().isBadRequest());
    }

    @Test
    void completingParentCompletesSubtasks() throws Exception {
        String token = token("tasks-cascade@example.com");
        String parent = create(token, Map.of("title", "Launch")).get("id").asText();
        create(token, Map.of("title", "Docs", "parentId", parent));
        create(token, Map.of("title", "Tests", "parentId", parent));

        JsonNode done = patchTask(token, parent + "/complete", null);
        expectAllSubtasksDone(token, parent, done);

        mvc.perform(get("/api/v1/tasks/" + parent).header("Authorization", "Bearer " + token))
                .andExpect(jsonPath("$.done").value(true))
                .andExpect(jsonPath("$.subtaskCount").value(2))
                .andExpect(jsonPath("$.subtaskDoneCount").value(2));
    }

    @Test
    void parentCompletesOnlyWhenEverySubtaskIsDone() throws Exception {
        String token = token("tasks-rollup@example.com");
        String parent = create(token, Map.of("title", "Release")).get("id").asText();
        String first = create(token, Map.of("title", "Tag", "parentId", parent)).get("id").asText();
        String second = create(token, Map.of("title", "Announce", "parentId", parent)).get("id").asText();

        mvc.perform(patch("/api/v1/tasks/" + first + "/complete")
                .header("Authorization", "Bearer " + token)
                .param("done", "true"))
                .andExpect(jsonPath("$.done").value(true));
        mvc.perform(get("/api/v1/tasks/" + parent).header("Authorization", "Bearer " + token))
                .andExpect(jsonPath("$.done").value(false));

        mvc.perform(patch("/api/v1/tasks/" + second + "/complete")
                .header("Authorization", "Bearer " + token)
                .param("done", "true"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/tasks/" + parent).header("Authorization", "Bearer " + token))
                .andExpect(jsonPath("$.done").value(true));
    }

    @Test
    void subtasksCannotNestDeeperThanOneLevel() throws Exception {
        String token = token("tasks-nesting@example.com");
        String parent = create(token, Map.of("title", "Parent")).get("id").asText();
        String child = create(token, Map.of("title", "Child", "parentId", parent)).get("id").asText();

        mvc.perform(post("/api/v1/tasks")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of("title", "Grandchild", "parentId", child))))
                .andExpect(status().isBadRequest());
    }

    @Test
    void deletingParentRemovesItsSubtasks() throws Exception {
        String token = token("tasks-delete@example.com");
        String parent = create(token, Map.of("title", "Trip")).get("id").asText();
        String child = create(token, Map.of("title", "Pack", "parentId", parent)).get("id").asText();

        mvc.perform(delete("/api/v1/tasks/" + parent).header("Authorization", "Bearer " + token))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/tasks/" + child).header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound());
    }

    @Test
    void updateCanEditFieldsAndClearDueDate() throws Exception {
        String token = token("tasks-update@example.com");
        String id = create(token, Map.of("title", "Draft", "dueDate", "2026-03-04T09:00:00Z"))
                .get("id").asText();

        mvc.perform(patch("/api/v1/tasks/" + id)
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(Map.of(
                        "title", "Final", "priority", 3, "clearDueDate", true))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Final"))
                .andExpect(jsonPath("$.priority").value(3))
                .andExpect(jsonPath("$.dueDate").isEmpty());
    }

    @Test
    void anonymousRequestsAreRejected() throws Exception {
        mvc.perform(get("/api/v1/tasks")).andExpect(status().isUnauthorized());
    }

    private void expectAllSubtasksDone(String token, String parentId, JsonNode parentView)
            throws Exception {
        org.assertj.core.api.Assertions.assertThat(parentView.get("done").asBoolean()).isTrue();
        org.assertj.core.api.Assertions.assertThat(parentView.get("subtaskDoneCount").asInt()).isEqualTo(2);
    }

    private JsonNode create(String token, Map<String, Object> body) throws Exception {
        String response = mvc.perform(post("/api/v1/tasks")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsString(body)))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        return mapper.readTree(response);
    }

    private JsonNode patchTask(String token, String path, Map<String, Object> body) throws Exception {
        MockHttpServletRequestBuilder request =
        patch("/api/v1/tasks/" + path).header("Authorization", "Bearer " + token);
        if (body != null) {
            request = request.contentType(MediaType.APPLICATION_JSON)
                    .content(mapper.writeValueAsString(body));
        }
        String response = mvc.perform(request).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        return mapper.readTree(response);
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
