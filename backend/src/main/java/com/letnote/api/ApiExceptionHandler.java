package com.letnote.api;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.*;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.validation.BindException;
import org.springframework.web.HttpMediaTypeNotSupportedException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.time.Instant;
import java.util.List;
import java.util.Map;

/**
 * Maps exceptions to a stable JSON error envelope. Internal errors never leak
 * stack traces or implementation details to clients.
 */
@RestControllerAdvice
public class ApiExceptionHandler {
  private static final org.slf4j.Logger log =
      org.slf4j.LoggerFactory.getLogger(ApiExceptionHandler.class);

  @ExceptionHandler(MethodArgumentNotValidException.class)
  ResponseEntity<?> validation(MethodArgumentNotValidException error) {
    List<String> details = error.getBindingResult().getFieldErrors().stream()
        .map(field -> field.getField() + ": " + field.getDefaultMessage())
        .toList();
    return body(HttpStatus.BAD_REQUEST, "Validation failed", details);
  }

  /**
   * A path or query value that cannot be converted (for example a non-UUID id
   * on a UUID-addressed endpoint) is a client error, not a server fault.
   */
  @ExceptionHandler(MethodArgumentTypeMismatchException.class)
  ResponseEntity<?> typeMismatch(MethodArgumentTypeMismatchException error) {
    return body(HttpStatus.BAD_REQUEST,
        "Invalid value for '" + error.getName() + "'", null);
  }

  @ExceptionHandler(MissingServletRequestParameterException.class)
  ResponseEntity<?> missingParameter(MissingServletRequestParameterException error) {
    return body(HttpStatus.BAD_REQUEST,
        "Missing required parameter '" + error.getParameterName() + "'", null);
  }

  @ExceptionHandler(BindException.class)
  ResponseEntity<?> bind(BindException error) {
    List<String> details = error.getBindingResult().getFieldErrors().stream()
        .map(field -> field.getField() + ": " + field.getDefaultMessage())
        .toList();
    return body(HttpStatus.BAD_REQUEST, "Validation failed", details);
  }

  @ExceptionHandler(NoResourceFoundException.class)
  ResponseEntity<?> noResource(NoResourceFoundException error) {
    return body(HttpStatus.NOT_FOUND, "Not found", null);
  }

  @ExceptionHandler(HttpMessageNotReadableException.class)
  ResponseEntity<?> unreadable(HttpMessageNotReadableException error) {
    return body(HttpStatus.BAD_REQUEST, "Malformed request body", null);
  }

  @ExceptionHandler(HttpMediaTypeNotSupportedException.class)
  ResponseEntity<?> mediaType(HttpMediaTypeNotSupportedException error) {
    return body(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "Use application/json", null);
  }

  @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
  ResponseEntity<?> method(HttpRequestMethodNotSupportedException error) {
    return body(HttpStatus.METHOD_NOT_ALLOWED, "Method not allowed", null);
  }

  @ExceptionHandler(AccessDeniedException.class)
  ResponseEntity<?> denied(AccessDeniedException error) {
    return body(HttpStatus.FORBIDDEN, "Access denied", null);
  }

  @ExceptionHandler(ResponseStatusException.class)
  ResponseEntity<?> status(ResponseStatusException error) {
    HttpStatus status = HttpStatus.resolve(error.getStatusCode().value());
    String message = error.getReason() == null ? "Request failed" : error.getReason();
    if (status == null) {
      status = HttpStatus.BAD_REQUEST;
    }
    return body(status, message, null,
        status == HttpStatus.TOO_MANY_REQUESTS ? Map.of("Retry-After", "900") : Map.of());
  }

  @ExceptionHandler(Exception.class)
  ResponseEntity<?> other(Exception error, HttpServletRequest request) {
    // Log the cause server-side so 500s are diagnosable; the client still gets
    // only the stable envelope and never sees a stack trace or internals.
    log.error("Unhandled error for {} {}", request.getMethod(), request.getRequestURI(), error);
    return body(HttpStatus.INTERNAL_SERVER_ERROR, "Internal server error", null);
  }

  private static ResponseEntity<Map<String, Object>> body(
      HttpStatus status, String message, List<String> details) {
    return body(status, message, details, Map.of());
  }

  private static ResponseEntity<Map<String, Object>> body(
      HttpStatus status, String message, List<String> details, Map<String, String> headers) {
    Map<String, Object> payload = new java.util.LinkedHashMap<>();
    payload.put("timestamp", Instant.now());
    payload.put("status", status.value());
    payload.put("error", message);
    if (details != null && !details.isEmpty()) {
      payload.put("details", details);
    }
    return ResponseEntity.status(status)
        .contentType(MediaType.APPLICATION_JSON)
        .headers(responseHeaders -> headers.forEach(responseHeaders::set))
        .body(payload);
  }
}
