package com.fincore.gateway.Controller;

import com.fincore.commonutilities.util.AesEncryptionUtil;
import com.fincore.gateway.JwtUtil.JweUtil;
import com.fincore.gateway.Service.LaunchService;
import com.fincore.gateway.Service.LoginService;
import com.fincore.gateway.Service.TokenSessionValidator;
import com.fincore.gateway.dto.*;
import com.fincore.gateway.utility.Constants;
import com.fincore.gateway.utility.LoginUtility;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseCookie;
import org.springframework.http.ResponseEntity;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import reactor.core.publisher.Mono;
import reactor.core.scheduler.Schedulers;
import tools.jackson.databind.ObjectMapper;
import com.nimbusds.jwt.EncryptedJWT;
import com.nimbusds.jwt.JWTClaimsSet;
import org.springframework.security.oauth2.jwt.BadJwtException;
import java.text.ParseException;
import java.util.UUID;

import java.time.Duration;
import java.util.*;

/**
 * REST controller for managing authentication workflows in a reactive Spring WebFlux application.
 *
 * <p>This controller provides endpoints for:
 * <ul>
 *   <li>User login with credential validation</li>
 *   <li>Token refresh using refresh tokens</li>
 *   <li>Logout with token invalidation</li>
 *   <li>Checking current user session status</li>
 *   <li>Password Update</li>
 *   <li>Returns public key to client to encrypt login payload with check user</li>
 * </ul>
 *
 * <p>All endpoints return a standardized {@link ApiResponse} structure to ensure consistent
 * client-side handling. Security is implemented using JWT-based stateless authentication,
 * integrated with Spring Security's reactive stack.
 *
 * <p><b>Note:</b> This controller is designed to work with non-blocking, reactive types
 * ({@link Mono}
 *
 * @author SHUBHANKAR DAS [Emp ID: V1018405]
 * <a href="mailto:shubhankar.das.cbstcs@sbi.co.in">shubhankar.das.cbstcs@sbi.co.in</a>
 * @version 3.0.0
 * @since 2026-11-03
 */
@Slf4j
@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private static final String USER_PREFIX = "USR:";
    private static final String AES_KEY_PREFIX = "AES:USR:";

    private final TokenSessionValidator validator;
    private final ReactiveStringRedisTemplate redisTemplate;
    private final LoginService loginService;
    private final ObjectMapper mapper;
    private final LaunchService launchService;
    private final AesEncryptionUtil aesUtil;

    @Value("${security.jwt.hmac-base64-secret:}")
    private String hmacSecret;

    @Value("${security.jwt.ttl-seconds:900}")
    private long accessTokenTtl;

    @Value("${security.jwt.refresh-ttl-seconds:43200}")
    private long refreshTokenTtl;

    @Value("${security.login.blocked-ips:}")
    private String blockedIpsConfig;

    @Value("${security.payload.rsa-public:}")
    private String rsaPublicPem;

    // =================================================================================================
    // INITIALIZATION & LOGIN
    // =================================================================================================

    /**
     * Replaces /start-prod. Called when the frontend application loads.
     * Delivers environment info and the RSA Public Key for login payload encryption.
     */
    @GetMapping("/init")
    public ResponseEntity<LaunchResponse> getLaunchData() {
        return ResponseEntity.ok(launchService.getLaunchDetails());
    }

    /**
     * LOGIN ENDPOINT
     * 1. Validates credentials (Blocking DB call on Elastic Scheduler).
     * 2. Generates Access Token & Refresh Token.
     * 3. Stores Access Token JTI in Redis (Session Start).
     * 4. Returns Access Token in Body, Refresh Token in HttpOnly Cookie.
     */
    @PostMapping(value = "/login", produces = MediaType.APPLICATION_JSON_VALUE)
    public Mono<ResponseEntity<ApiResponse<?>>> login(
            ServerHttpRequest request, ServerHttpResponse response, @RequestBody @Valid UserDto payload) {
        final String clientIp = LoginUtility.getClientIp(request);
        log.info("Login request for user: {} from IP: {}", maskUserIdForLog(payload.getUserId()), LoginUtility.sanitizeLog(clientIp));

        // 1. IP BLOCK CHECK
        if (isIpBlocked(clientIp)) {
            return Mono.just(ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(ApiResponse.error("Access denied: Your IP address is blocked.", "IP_BLOCKED")));
        }

        return Mono.fromCallable(() -> loginService.verifyUserCredentials(payload, clientIp))
                .subscribeOn(Schedulers.boundedElastic())
                .flatMap(user -> {

                    // =========================================================
                    // CASE 1: INVALID CREDENTIALS (Wrong Password / Locked)
                    // =========================================================
                    if (!user.isValidCredentials()) {

                        log.warn("Login Failed for user: {}. Reason: {}", maskUserIdForLog(payload.getUserId()), user.getMessage());

                        // Build response to show Attempts Left
                        LoginResponseDTO errorResponse = LoginResponseDTO.builder()
                                .userId(user.getUserId())
                                .validCredentials(false)
                                .userStatus(user.getUserStatus())
                                .passwordLoginStatus(user.getPasswordLoginStatus())
                                .attemptsLeft(user.getAttemptsLeft()) // <--- PASS COUNT TO FRONTEND
                                .error(user.getMessage())
                                .build();

                        // If attempts are 0 OR status is INACTIVE -> 403 Forbidden (Locked)
                        // Otherwise -> 401 Unauthorized (Try again)
                        HttpStatus status = (user.getAttemptsLeft() == 0) ||
                                user.isAccountLocked() ||
                                Constants.INACTIVE.equalsIgnoreCase(user.getPasswordLoginStatus())
                                ? HttpStatus.FORBIDDEN
                                : HttpStatus.UNAUTHORIZED;

                        return Mono.just(ResponseEntity.status(status)
                                .body(ApiResponse.success(errorResponse, user.getMessage())));
                    }

//                    // =========================================================
//                    // CASE 2: PASSWORD EXPIRED (Force Update)
//                    // =========================================================
//                    if (user.isUpdatePassword()) {
//                        log.info("Password expired for user {}", maskUserIdForLog(user.getUserId()));
//                        return Mono.just(ResponseEntity.status(HttpStatus.PRECONDITION_REQUIRED) // 428
//                                .body(ApiResponse.error("Password expired. Update required.", "UPDATE_REQUIRED")));
//                    }

                    // =========================================================
                    // CASE 3: CONFIG ERROR
                    // =========================================================
                    if (hmacSecret == null || hmacSecret.isBlank()) {
                        return Mono.just(ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                                .body(ApiResponse.error("Server Config Error", "CONFIG_ERROR")));
                    }

                    // =========================================================
                    // Dynamic Routing based on MFA Flag
                    // =========================================================
                    if (user.isOtpRequired()) {
                        log.info("MFA Enabled: Routing user {} to OTP Phase.", maskUserIdForLog(user.getUserId()));
                        return loginService.initiateOtpPhase(user)
                                .map(otpDto -> {
                                    String msg = (otpDto.getMessage() != null && !otpDto.getMessage().isBlank())
                                            ? otpDto.getMessage()
                                            : "OTP Sent to registered contacts.";
                                    return ResponseEntity.status(HttpStatus.ACCEPTED)
                                            .body(ApiResponse.<OtpInitiatedResponseDTO>success(otpDto, msg));
                                });
                    } else {
                        log.info("MFA Disabled: Routing user {} to Direct Login.", maskUserIdForLog(user.getUserId()));
                        return generateSessionAndTokens(user, response);
                    }
                });
    }


    // =================================================================================================
    // REFRESH TOKEN METHOD
    // =================================================================================================

    /**
     * REFRESH TOKEN ENDPOINT
     * 1. Reads Refresh Token from Cookie.
     * 2. Validates JWE decryption & Expiry.
     * 3. Checks Redis to ensure User Session is still valid/active.
     * 4. Rotates Tokens (New JWE Access Token + New JWE Refresh Cookie).
     */
    @PostMapping(value = "/refresh-token", produces = MediaType.APPLICATION_JSON_VALUE)
    public Mono<ApiResponse<LoginResponseDTO>> refreshToken(ServerHttpRequest request, ServerHttpResponse response) {
        org.springframework.http.HttpCookie cookie = request.getCookies().getFirst("refresh_token");
        String refreshToken = (cookie != null) ? cookie.getValue() : null;

        if (refreshToken == null || refreshToken.isBlank()) {
            log.warn("Refresh failed: No refresh token cookie.");
            return Mono.error(new ResponseStatusException(HttpStatus.BAD_REQUEST, "Missing refresh token cookie"));
        }

        // JWE CHANGE: Using manual decryption helper
        return decryptTokenManually(refreshToken)
                .subscribeOn(Schedulers.boundedElastic())
                .flatMap(claims -> {
                    String userId = claims.getSubject();
                    String userKey = USER_PREFIX + userId;
                    log.info("Refreshing Token for User: {}", maskUserIdForLog(userId));

                    // Check Session in Redis
                    return redisTemplate.opsForValue().get(userKey)
                            .switchIfEmpty(Mono.defer(() -> {
                                log.warn("Redis returned EMPTY for user: {}. Session expired.", maskUserIdForLog(userId));
                                return Mono.error(new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Session expired. Please login again."));
                            }))
                            .flatMap(currentJti -> {
                                log.info("Session Active in Redis. Fetching Full Profile.");

                                return Mono.fromCallable(() -> loginService.getUserProfile(userId))
                                        .subscribeOn(Schedulers.boundedElastic())
                                        .flatMap(userDto -> {
                                            if (userDto == null) {
                                                return Mono.error(new ResponseStatusException(HttpStatus.NOT_FOUND, "User not found"));
                                            }

                                            return Mono.fromCallable(() -> loginService.fetchRoleWiseData(userId))
                                                    .subscribeOn(Schedulers.boundedElastic())
                                                    .flatMap(roleData -> fetchAndExtendAesKey(userId)
                                                            .flatMap(existingAesKey -> {

                                                                String newJti = UUID.randomUUID().toString();

                                                                @SuppressWarnings("unchecked")
                                                                Map<String, Object> claimsMap = mapper.convertValue(userDto.getUser(), Map.class);
                                                                claimsMap.put("jti", newJti);

                                                                // Generate New JWE Tokens
                                                                String newAccessToken = JweUtil.generateJwe(existingAesKey, userId, accessTokenTtl, claimsMap);

                                                                Map<String, Object> refreshClaims = Map.of("type", "refresh", "jti", UUID.randomUUID().toString());
                                                                String newRefreshToken = JweUtil.generateJwe(existingAesKey, userId, refreshTokenTtl, refreshClaims);

                                                                response.addCookie(createRefreshTokenCookie(newRefreshToken));

                                                                // THE FIX: Use .then(Mono.fromCallable(...)) instead of .map() for Mono<Void>
                                                                return validator.registerUserSession(userId, newJti)
                                                                        .then(Mono.fromCallable(() -> {
                                                                            // Add the AES Key to the HTTP Response Headers
                                                                            // Fortify Fix: Strip CR/LF before setting HTTP response header to prevent Header Manipulation
                                                                            response.getHeaders().add("X-Payload-Key", existingAesKey.replaceAll("[\\r\\n]", ""));

                                                                            // Build Response
                                                                            return ApiResponse.success(
                                                                                    LoginResponseDTO.builder()
                                                                                            .accessToken(newAccessToken)
                                                                                            .userId(userId)
                                                                                            .jti(newJti)
                                                                                            .expiresIn(accessTokenTtl)
                                                                                            .validCredentials(true)
                                                                                            .roleData(roleData)
                                                                                            .userStatus(userDto.getUserStatus())
                                                                                            .passwordLoginStatus(userDto.getPasswordLoginStatus())
                                                                                            .sub(userId)
                                                                                            .build(),
                                                                                    "Token refreshed successfully"
                                                                            );
                                                                        }));
                                                            }));
                                        });
                            });
                });
    }



    // =================================================================================================
    // LOGOUT METHOD
    // =================================================================================================

    /**
     * LOGOUT ENDPOINT
     * Handles:
     * 1. Valid Tokens -> Standard Logout
     * 2. Expired Tokens -> Manually extracts claims via JWE Decryption -> Cleans up Redis if JTI matches
     * 3. Concurrent Logins -> Blacklists current token, but PRESERVES the active session in Redis
     * 4. Missing/Malformed Tokens -> Clears cookies and returns success (Idempotent)
     */
    @PostMapping(value = "/logout", produces = MediaType.APPLICATION_JSON_VALUE)
    public Mono<ResponseEntity<ApiResponse<LoginResponseDTO>>> logout(
            JwtAuthenticationToken jwtAuth, ServerHttpRequest request, ServerHttpResponse response) {

        // 1. Clearing the Refresh Token Cookie (Idempotent)
        response.addCookie(createEmptyCookie());
        String tokenString = null;

        // Strategy A: Valid Context
        if (jwtAuth != null && jwtAuth.getToken() != null) {
            tokenString = jwtAuth.getToken().getTokenValue();
        }
        // Strategy B: Manual Header Extraction (Expired Tokens)
        else {
            String header = request.getHeaders().getFirst("Authorization");
            if (header != null && header.startsWith("Bearer ")) {
                tokenString = header.substring(7);
            }
        }

        // 3. Fast Exit: If no token found anywhere, just return success so frontend can clear state
        if (tokenString == null || tokenString.isBlank()) {
            log.warn("Logout called without token. Cleaning up cookies only.");
            return Mono.just(ResponseEntity.ok(
                    ApiResponse.<LoginResponseDTO>success(
                            LoginResponseDTO.builder().userId("anonymous").build(),
                            "Logged out (No Token)"
                    )
            ));
        }

        final String finalToken = tokenString;

        // 4. Processing Chain (JWE CHANGE: Use decryptTokenManually instead of JJWT extractClaims)
        return decryptTokenManually(finalToken)
                .subscribeOn(Schedulers.boundedElastic())
                .flatMap(claims -> {
                    String userId = claims.getSubject();
                    // JWE CHANGE: Nimbus uses getJWTID() instead of getId()
                    String incomingJti = claims.getJWTID();

                    if (userId == null || incomingJti == null) {
                        return Mono.just(ResponseEntity.ok(
                                ApiResponse.<LoginResponseDTO>success(null, "Invalid Token Claims during logout")
                        ));
                    }

                    log.info("Logout Processing for User: {} | JTI: {}", maskUserIdForLog(userId), LoginUtility.sanitizeLog(incomingJti));

                    // 5. Blacklist the Token (Always blacklist the incoming token)
                    return validator.blacklistToken(incomingJti)
                            .then(redisTemplate.opsForValue().get(USER_PREFIX + userId))
                            .flatMap(activeJti -> {
                                // 6. Conditional Redis Cleanup
                                if (activeJti != null && activeJti.equals(incomingJti)) {
                                    // SCENARIO: Normal Logout. The session in Redis belongs to THIS token.
                                    log.info("Session MATCH. Deleting active session for user: {}", maskUserIdForLog(userId));
                                    return validator.clearUserSession(userId)
                                            .then(redisTemplate.delete(AES_KEY_PREFIX + userId))
                                            .then(Mono.just(ResponseEntity.ok(
                                                    ApiResponse.<LoginResponseDTO>success(
                                                            LoginResponseDTO.builder().userId(userId).error("Logged out").build(),
                                                            "Logged out successfully"
                                                    )
                                            )));
                                } else {
                                    // SCENARIO: Concurrent Login.
                                    log.warn("Session MISMATCH or ALREADY GONE. Active JTI: {}. Incoming JTI: {}. Preserving Redis Session.", LoginUtility.sanitizeLog(activeJti), LoginUtility.sanitizeLog(incomingJti));
                                    return Mono.just(ResponseEntity.ok(
                                            ApiResponse.<LoginResponseDTO>success(
                                                    LoginResponseDTO.builder().userId(userId).error("Logged out (Concurrent Session Preserved)").build(),
                                                    "Logged out (Concurrent Session Preserved)"
                                            )
                                    ));
                                }
                            })
                            // If key is missing in Redis (Already timed out), return success
                            .switchIfEmpty(Mono.just(ResponseEntity.ok(
                                    ApiResponse.<LoginResponseDTO>success(
                                            LoginResponseDTO.builder().userId(userId).error("Logged out (Session already expired)").build(),
                                            "Logged out (Session already expired)"
                                    )
                            )));
                })
                .onErrorResume(e -> {
                    log.error("Logout Unexpected Error: {}", e.getMessage());
                    return Mono.just(ResponseEntity.ok(
                            ApiResponse.<LoginResponseDTO>success(null, "Logged out (System Error handled or Token already expired)")
                    ));
                });
    }


    // =================================================================================================
    // UPDATE-PASSWORD, VERIFY-OTP, RESEND-OTP
    // =================================================================================================

    @PostMapping(value = "/update-password")
    public Mono<ApiResponse<UpdatePasswordDTO>> updatePassword(
            @RequestBody @Valid UpdatePasswordDTO dto, Authentication authentication) {
        if (authentication != null && authentication.isAuthenticated() && authentication.getName() != null) {
            String authenticatedUserId = authentication.getName().trim();
            String targetUserId = dto.getUserId() != null ? dto.getUserId().trim() : "";
            if (!authenticatedUserId.equalsIgnoreCase(targetUserId)) {
                return Mono.error(new ResponseStatusException(
                        HttpStatus.FORBIDDEN, "Access denied: Cannot update password for another user."));
            }
            dto.setUserId(authenticatedUserId);
        }
        return Mono.fromCallable(() -> loginService.updatePassword(dto))
                .subscribeOn(Schedulers.boundedElastic())
                .map(result -> ApiResponse.success(result, result.getMessage()));
    }

    @PostMapping(value = "/verify-otp", produces = MediaType.APPLICATION_JSON_VALUE)
    public Mono<ResponseEntity<ApiResponse<?>>> verifyOtp(
            @RequestBody @Valid VerifyOtpRequestDTO requestDto, ServerHttpResponse response) {
        log.info("OTP Verification for TxId: {}", LoginUtility.sanitizeLog(requestDto.getTransactionId()));

        return loginService.verifyOtpAndGetUser(requestDto)
                .flatMap(userDto -> generateSessionAndTokens(userDto, response));
    }

    @PostMapping(value = "/resend-otp", produces = MediaType.APPLICATION_JSON_VALUE)
    public Mono<ResponseEntity<ApiResponse<OtpResendResponseDTO>>> resendOtp(
            @RequestBody @Valid ResendOtpRequestDTO requestDto, ServerHttpRequest request) {

        log.info("OTP Resend for TxId: {}", LoginUtility.sanitizeLog(requestDto.getTransactionId()));

        return loginService.resendOtp(requestDto, LoginUtility.getClientIp(request))
                .map(responseDto -> {
                    String msg = (responseDto.getMessage() != null && !responseDto.getMessage().isBlank())
                            ? responseDto.getMessage()
                            : "A new OTP has been dispatched.";
                    return ResponseEntity.status(HttpStatus.ACCEPTED)
                            .body(ApiResponse.success(responseDto, msg));
                });
    }


    // =========================================================================================================
    //                                          GENERATE SESSION METHOD
    // =========================================================================================================

    /**
     * Generate Session and Tokens after successful logic pass for both /login and /verify-otp
     */
    private Mono<ResponseEntity<ApiResponse<?>>> generateSessionAndTokens(UserDto user, ServerHttpResponse response) {
        log.info("Generating JWE Tokens for authenticated session.");

        // JWE CHANGE: Because JWE needs the encryption key first, we generate/fetch it before token creation.
        return generateAndStoreAesKey(user.getUserId())
                .flatMap(aesKey -> Mono.defer(() -> Mono.fromCallable(() -> loginService.fetchRoleWiseData(user.getUserId())))
                        .subscribeOn(Schedulers.boundedElastic())
                        .flatMap(roleData -> {

                            // JWE CHANGE: Explicitly generate JTI and put it in claims (can't read it after encryption)
                            String jti = UUID.randomUUID().toString();

                            @SuppressWarnings("unchecked")
                            Map<String, Object> claimsMap = mapper.convertValue(user.getUser(), Map.class);
                            claimsMap.put("jti", jti);

                            // Generate JWE strings
                            String accessToken = JweUtil.generateJwe(aesKey, user.getUserId(), accessTokenTtl, claimsMap);

                            Map<String, Object> refreshClaims = Map.of("type", "refresh", "jti", UUID.randomUUID().toString());
                            String refreshToken = JweUtil.generateJwe(aesKey, user.getUserId(), refreshTokenTtl, refreshClaims);

                            response.addCookie(createRefreshTokenCookie(refreshToken));

                            // Register JWT Session
                            return validator.registerUserSession(user.getUserId(), jti)
                                    .thenReturn(ResponseEntity.ok()
                                            .header("X-Payload-Key", aesKey.replaceAll("[\\r\\n]", ""))
                                            .body(ApiResponse.success(
                                                    LoginResponseDTO.builder()
                                                            .userId(user.getUserId())
                                                            .validCredentials(true)
                                                            .accessToken(accessToken)
                                                            .tokenType("Bearer")
                                                            .expiresIn(accessTokenTtl)
                                                            .sub(user.getUserId())
                                                            .jti(jti)
                                                            .roleData(roleData)
                                                            .userStatus(user.getUserStatus())
                                                            .passwordLoginStatus(user.getPasswordLoginStatus())
                                                            .attemptsLeft(null)
                                                            .build(),
                                                    "Login successful"
                                            )));
                        }));
    }


    // =========================================================================================================
    //                                              HELPERS
    // =========================================================================================================

    private String sanitizeIp(String rawIp) {
        if (rawIp == null) return "";
        String ip = rawIp;
        if (ip.startsWith("/")) ip = ip.substring(1);
        int colonIndex = ip.indexOf(':');
        if (colonIndex != -1) ip = ip.substring(0, colonIndex);
        return ip;
    }

    private boolean isIpBlocked(String rawClientIp) {
        if (blockedIpsConfig == null || blockedIpsConfig.trim().isEmpty()) return false;
        String cleanIp = sanitizeIp(rawClientIp);
        List<String> blockedIps = Arrays.asList(blockedIpsConfig.split("\\s*,\\s*"));
        boolean blocked = blockedIps.contains(cleanIp);
        if (blocked) {
            log.warn("Blocked IP Match Found: Raw='{}' -> Clean='{}'", LoginUtility.sanitizeLog(rawClientIp), LoginUtility.sanitizeLog(cleanIp));
        }
        return blocked;
    }

    /**
     * Creates a secure HttpOnly cookie for the refresh token.
     * Prevents XSS attacks as JavaScript cannot read this cookie.
     * <p>
     * CONFIG NOTE:
     * - secure(false): Allows HTTP (Localhost). Set to true in PROD with HTTPS.
     * - sameSite("Lax"): Allows cross-origin navigation in Localhost dev.
     * - path("/"): Ensures cookie is sent to all auth endpoints.
     */
    private ResponseCookie createRefreshTokenCookie(String token) {
        return ResponseCookie.from("refresh_token", token)
                .httpOnly(true)
                .secure(true) // Set to true in PROD
                .path("/")
                .maxAge(Duration.ofSeconds(refreshTokenTtl))
                .sameSite("Strict")
                .build();
    }

    /**
     * Creates an empty cookie to clear the refresh token on logout.
     */
    private ResponseCookie createEmptyCookie() {
        return ResponseCookie.from("refresh_token", "")
                .httpOnly(true)
                .secure(true) // Set to true in PROD
                .path("/")
                .maxAge(0)
                .sameSite("Strict")
                .build();
    }

    /**
     * Helper to generate a new AES key if one doesn't exist.
     */
    private String generateNewAesKey() {
        return aesUtil.generateBase64SessionKey();
    }


    /**
     * Generates a new AES key and saves it to Redis. Used during Initial Login.
     * UPDATED: Added defensive trimming and deep Redis write telemetry.
     */
    private Mono<String> generateAndStoreAesKey(String userId) {
        // Defensive trimming to prevent invisible whitespace from breaking Redis lookups
        final String cleanUserId = userId != null ? userId.trim() : "";
        final String redisKey = AES_KEY_PREFIX + cleanUserId;

        return Mono.fromCallable(this::generateNewAesKey)
                .flatMap(aesKey -> {
                    log.info("Attempting to write AES key to Redis (TTL: {} seconds)", refreshTokenTtl);

                    return redisTemplate.opsForValue()
                            .set(redisKey, aesKey, Duration.ofSeconds(refreshTokenTtl))
                            .doOnSuccess(success -> {
                                if (Boolean.TRUE.equals(success)) {
                                    log.info("SUCCESS: AES Key definitively written to Redis.");
                                } else {
                                    // If Redis returns false, the write was rejected (often due to TTL issues or cluster routing)
                                    log.warn("WARNING: Redis returned FALSE. The AES key was NOT saved.");
                                }
                            })
                            .doOnError(error -> log.error("CRITICAL ERROR writing AES key to Redis: {}", error.getMessage(), error))
                            .thenReturn(aesKey);
                });
    }

    /**
     * Fetches the existing AES key, heals it if missing, and extends the TTL. Used during Refresh.
     * Added defensive trimming.
     */
    private Mono<String> fetchAndExtendAesKey(String userId) {
        final String cleanUserId = userId != null ? userId.trim() : "";
        final String redisKey = AES_KEY_PREFIX + cleanUserId;

        return redisTemplate.opsForValue().get(redisKey)
                .switchIfEmpty(Mono.defer(() -> {
                    log.warn("AES key missing/evicted during refresh. Generating new fallback key.");
                    return Mono.just(generateNewAesKey());
                }))
                .flatMap(aesKey ->
                        redisTemplate.opsForValue()
                                .set(redisKey, aesKey, Duration.ofSeconds(refreshTokenTtl))
                                .thenReturn(aesKey)
                );
    }

    /**
     * Helper method to manually decrypt a JWE token.
     * Used for endpoints outside the standard Spring Security filter chain (Refresh/Logout).
     */
    private Mono<JWTClaimsSet> decryptTokenManually(String jweToken) {
        return Mono.fromCallable(() -> {
            try {
                return EncryptedJWT.parse(jweToken);
            } catch (ParseException e) {
                throw new BadJwtException("Invalid token format");
            }
        }).flatMap(encryptedJWT -> {
            String userId = encryptedJWT.getHeader().getKeyID();
            if (userId == null) {
                return Mono.error(new BadJwtException("Missing kid header"));
            }

            return redisTemplate.opsForValue().get(AES_KEY_PREFIX + userId)
                    .switchIfEmpty(Mono.error(new BadJwtException("Session expired or AES key missing")))
                    .map(aesKey -> JweUtil.decryptJwe(jweToken, aesKey));
        });
    }

    /**
     * Cleanses and masks user identifiers before writing to logs to prevent Privacy Violations
     * and Log Forging while preserving minimal diagnostic traceability.
     */
    private static String maskUserIdForLog(String userId) {
        if (userId == null) {
            return "unknown";
        }
        String sanitized = LoginUtility.sanitizeLog(userId).trim();
        if (sanitized.isEmpty()) {
            return "unknown";
        }
        int len = sanitized.length();
        if (len <= 2) {
            return "***";
        }
        char[] masked = new char[len];
        for (int i = 0; i < len; i++) {
            if (i < 2 || (len > 4 && i >= len - 2)) {
                masked[i] = sanitized.charAt(i);
            } else {
                masked[i] = '*';
            }
        }
        return new String(masked);
    }

}


