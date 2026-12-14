package com.letnote.repository;

import com.letnote.model.UserSettings;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UserSettingsRepository
    extends JpaRepository<UserSettings, UUID> {
}