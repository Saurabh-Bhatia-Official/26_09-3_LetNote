package com.letnote.dto.user;

import com.letnote.model.User;
import java.time.Instant;

public record UserProfileResponse(
    Long id,
    String email,
    String displayName,
    Instant createdAt
) {
    public static UserProfileResponse from(User user) {
        return new UserProfileResponse(
            user.getPublicId(),
            user.getEmail(),
            user.getDisplayName(),
            user.getCreatedAt()
        );
    }
}