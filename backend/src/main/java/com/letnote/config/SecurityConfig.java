package com.letnote.config;

import com.letnote.security.JwtFilter;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.HttpStatusEntryPoint;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.security.web.header.writers.ReferrerPolicyHeaderWriter;
import org.springframework.security.web.header.writers.StaticHeadersWriter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.Arrays;
import java.util.List;

@Configuration
public class SecurityConfig {

  @Bean
  UrlBasedCorsConfigurationSource corsConfigurationSource(
      @Value("${letnote.cors.allowed-origin-patterns}") String origins) {
    var config = new CorsConfiguration();
    config.setAllowedOriginPatterns(Arrays.stream(origins.split(","))
        .map(String::trim)
        .filter(value -> !value.isEmpty())
        .toList());
    config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
    config.setAllowedHeaders(List.of("Authorization", "Content-Type", "Accept", "X-Requested-With"));
    config.setExposedHeaders(List.of("Location"));
    config.setMaxAge(3600L);
    config.setAllowCredentials(false);
    var source = new UrlBasedCorsConfigurationSource();
    source.registerCorsConfiguration("/**", config);
    return source;
  }

  @Bean
  PasswordEncoder passwordEncoder() {
    // Cost 12 keeps hashing ~250ms on modern hardware, balancing brute-force
    // resistance against login latency.
    return new BCryptPasswordEncoder(12);
  }

  @Bean
  FilterRegistrationBean<JwtFilter> jwtFilterRegistration(JwtFilter filter) {
    // The filter runs inside the Spring Security chain only; disable the
    // servlet-container auto registration to avoid double execution.
    var registration = new FilterRegistrationBean<>(filter);
    registration.setEnabled(false);
    return registration;
  }

  @Bean
  SecurityFilterChain filterChain(
      HttpSecurity http,
      JwtFilter jwt,
      @Value("${letnote.h2-console-enabled:false}") boolean h2ConsoleEnabled) throws Exception {
    java.util.List<String> publicPaths = new java.util.ArrayList<>(java.util.List.of(
        "/api/v1/auth/register",
        "/api/v1/auth/login",
        "/api/v1/auth/refresh",
        "/actuator/health",
        "/actuator/health/**"));
    if (h2ConsoleEnabled) {
      publicPaths.add("/h2-console/**");
    }

    return http
        .csrf(csrf -> {
          // Stateless bearer-token API: CSRF tokens are unnecessary. The H2
          // console (local development only) needs CSRF disabled to render.
          csrf.disable();
        })
        .cors(Customizer.withDefaults())
        .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
        .exceptionHandling(handling -> handling
            .authenticationEntryPoint(new HttpStatusEntryPoint(HttpStatus.UNAUTHORIZED))
            .accessDeniedHandler(
                (request, response, error) -> response.sendError(HttpStatus.FORBIDDEN.value(), "Access denied")))
        .authorizeHttpRequests(auth -> {
          auth.requestMatchers(publicPaths.toArray(String[]::new)).permitAll();
          auth.anyRequest().authenticated();
        })
        // Security headers. HSTS is intentionally left to the TLS terminator so
        // local http:// development is not pinned to https by the browser.
        .headers(headers -> headers
            .contentTypeOptions(Customizer.withDefaults())
            .referrerPolicy(referrer -> referrer
                .policy(ReferrerPolicyHeaderWriter.ReferrerPolicy.NO_REFERRER))
            .addHeaderWriter(new StaticHeadersWriter("Permissions-Policy",
                "camera=(), microphone=(), geolocation=(), payment=()")))
        .addFilterBefore(jwt, UsernamePasswordAuthenticationFilter.class)
        .build();
  }
}
