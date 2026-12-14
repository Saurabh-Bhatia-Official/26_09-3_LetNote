package com.letnote.service;

import com.letnote.config.JwtService;
import com.letnote.dto.auth.AuthResponse;
import com.letnote.dto.auth.LoginRequest;
import com.letnote.dto.auth.RegisterRequest;
import com.letnote.dto.auth.UserResponse;
import com.letnote.model.User;
import com.letnote.repository.UserRepository;
import jakarta.persistence.EntityManager;
import java.util.Locale;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final EntityManager entityManager;

    public AuthService(
        UserRepository userRepository,
        PasswordEncoder passwordEncoder,
        JwtService jwtService,
        EntityManager entityManager
    ) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.entityManager = entityManager;
    }

    @Transactional
    public UserResponse register(RegisterRequest request) {
        String email = normalizeEmail(request.email());

        if (userRepository.existsByEmail(email)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Email is already registered"
            );
        }

        String passwordHash = passwordEncoder.encode(request.password());

        User user = new User(
            email,
            passwordHash,
            request.displayName().trim()
        );

        User savedUser = userRepository.saveAndFlush(user);
        entityManager.refresh(savedUser);

        // Registration par token nahi, sirf user details return hongi.
        return UserResponse.from(savedUser);
    }

    @Transactional(readOnly = true)
    public AuthResponse login(LoginRequest request) {
        String email = normalizeEmail(request.email());

        User user = userRepository.findByEmail(email)
            .filter(User::isEnabled)
            .filter(found ->
                passwordEncoder.matches(
                    request.password(),
                    found.getPasswordHash()
                )
            )
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.UNAUTHORIZED,
                "Invalid email or password"
            ));

        // Access token sirf login ke waqt generate hoga.
        return createAuthResponse(user);
    }

    private AuthResponse createAuthResponse(User user) {
        String token = jwtService.createAccessToken(
            user.getId(),
            user.getEmail(),
            user.getRole()
        );

        return new AuthResponse(
            token,
            "Bearer",
            jwtService.getExpirationSeconds(),
            UserResponse.from(user)
        );
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }
}