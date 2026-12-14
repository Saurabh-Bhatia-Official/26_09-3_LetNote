package com.letnote.dto;

import static org.junit.jupiter.api.Assertions.assertEquals;

import com.letnote.dto.auth.UserResponse;
import com.letnote.dto.user.UserProfileResponse;
import com.letnote.model.User;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

class UserPublicIdResponseTest {

    @Test
    void authAndProfileResponsesExposePublicIdAsId() {
        UUID internalId = UUID.randomUUID();
        User user = new User("user@example.com", "password-hash", "User");
        ReflectionTestUtils.setField(user, "id", internalId);
        ReflectionTestUtils.setField(user, "publicId", 42L);

        assertEquals(internalId, user.getId());
        assertEquals(42L, UserResponse.from(user).id());
        assertEquals(42L, UserProfileResponse.from(user).id());
    }
}
