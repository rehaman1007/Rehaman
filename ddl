package com.fincore.gateway.Service;

import com.fincore.gateway.Config.KeyUtils;
import com.fincore.gateway.dto.*;
import com.fincore.gateway.model.LoginAttempt;
import com.fincore.gateway.model.LoginParam;
import com.fincore.gateway.model.User;
import com.fincore.gateway.model.UserRoles;
import com.fincore.gateway.repository.BranchRepository;
import com.fincore.gateway.repository.LoginAttemptRepository;
import com.fincore.gateway.repository.RolePermissionsRepository;
import com.fincore.gateway.repository.UserRepository;
import com.fincore.gateway.utility.Constants;
import com.fincore.gateway.utility.LoginUtility;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.orm.jpa.JpaSystemException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import reactor.core.publisher.Mono;
import reactor.core.scheduler.Scheduler;
import reactor.core.scheduler.Schedulers;

import java.security.SecureRandom;
import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Service implementation handling user login/verification, menu resolution, and password updates.
 *
 * <p><strong>Responsibilities</strong>
 * <ul>
 *   <li>Validate credentials (password-based and LDAP-based)</li>
 *   <li>Issue HS256 JWTs and embed limited user/role claims</li>
 *   <li>Transform role permissions into menu responses</li>
 *   <li>Track login attempts and enforce wrong password limits</li>
 * </ul>
 *
 * <p><strong>Notes</strong>
 * <ul>
 *   <li>JWT generation uses an HMAC Base64 secret; ensure it is configured for the environment.</li>
 *   <li>{@code BCryptPasswordEncoder} is created locally for convenience; consider injecting a singleton bean instead.</li>
 *   <li>Write operations are wrapped in {@link Transactional} where appropriate.</li>
 * </ul>
 *
 * @author SHUBHANKAR DAS [Emp ID: V1018405]
 * <a href="mailto:shubhankar.das.cbstcs@sbi.co.in">shubhankar.das.cbstcs@sbi.co.in</a>
 * @version 3.0.0
 * @since 2026-11-11
 */
@Slf4j
@Service("LoginService")
@RequiredArgsConstructor
public class LoginServiceImpl implements LoginService {

    private static final SecureRandom SECURE_RANDOM = new SecureRandom();
    private static final Pattern SIX_DIGIT_OTP_PATTERN = Pattern.compile("^\\d{6}$");
    private static final Pattern SAFE_USER_ID_PATTERN = Pattern.compile("^[a-zA-Z0-9_.@-]{1,64}$");
    private static final String ALLOWED_USER_ID_CHARS = "abcdefghijklmnopqrstuvwxyz0123456789_.@-";

    /**
     * Prefer injecting a singleton bean; retained local instance for compatibility.
     */
    private final PasswordEncoder passwordEncoder;

    // ======= Config =======
    private final UserRepository userRepository;
    private final LoginAttemptRepository loginAttemptRepository;

    // ======= Dependencies =======
    private final LoginParamCacheService loginParamCacheService;
    private final RolePermissionsRepository rolePermissionsRepository;
    private final MenuService menuService;
    private final BranchRepository branchRepository;
    private final Scheduler ldapScheduler;
    private final AdAuthenticationService adAuthenticationService;

    // ========== OTP ==========
    private final OtpSessionService otpSessionService;
    private final OtpKafkaProducer otpKafkaProducer;

    @Value("${security.payload.rsa-private:}")
    private String rsaPrivatePem;

    /**
     * Base64-encoded HMAC secret used to sign HS256 JWTs.
     */
    @Value("${security.jwt.hmac-base64-secret:}")
    private String hmacSecret;

    /**
     * Token time-to-live in seconds.
     */
    @Value("${security.jwt.ttl-seconds:900}")
    private long ttlSeconds;

    // =========================================================================================
    //                                    AUTH METHODS
    // =========================================================================================

    /**
     * Fetches role-wise permissions for the given user and transforms them into a menu response.
     * Served from jittered Caffeine cache (8m-12m TTL) to prevent repetitive 3-table DB joins.
     *
     * @param userId ID of the user
     * @return {@link MenuResponse} built from ordered permissions; empty if none or on error
     */
    @Transactional(readOnly = true)
    @Override
    public MenuResponse fetchRoleWiseData(String userId) {
        final String cleanUserId = sanitizeAndValidateUserId(userId);
        if (cleanUserId.isEmpty()) {
            return new MenuResponse(Collections.emptyList());
        }
        final String maskedUserId = maskUserIdForLog(cleanUserId);
        log.info("Fetching role-wise data for userId: {}", maskedUserId);
        try {
            return loginParamCacheService.getCachedMenuResponse(cleanUserId, key -> {
                List<PermissionRow> rows = rolePermissionsRepository.findAllPermissionsByUserId(key);

                if (rows == null || rows.isEmpty()) {
                    log.info("No permissions found for userId: {}", maskedUserId);
                    return new MenuResponse(Collections.emptyList());
                }
                return menuService.transformFromProjection(rows);
            });
        } catch (Exception e) {
            log.error("Error fetching permissions for userId: {}", maskedUserId, e);
            return new MenuResponse(Collections.emptyList());
        }
    }


    /**
     * Verifies user credentials and, on success, builds {@link UserDto} populated with an access token and token data.
     * <p>Also records the login attempt and enforces password attempt limits.</p>
     * NOTE: Local password expiration checks have been disabled as per enterprise environment config.</p>
     *
     * @param userCredentials payload containing {@code userId} and (for password mode) {@code password}
     * @param clientIp        caller's IP address for audit
     * @return {@link UserDto} with validity flags, statuses, and (if valid) a signed access token
     */
    public UserDto verifyUserCredentials(UserDto userCredentials, String clientIp) {

        final String userId = sanitizeAndValidateUserId(userCredentials.getUserId());
        final String maskedUserId = maskUserIdForLog(userId);
        final String encryptedPassword = userCredentials.getPassword();

        UserDto result = new UserDto();
        result.setUserId(userId);

        // Anti-Enumeration Generic Message
        String genericAuthError = "Invalid User ID or Password.";

        if (userId.isEmpty()) {
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage(genericAuthError);
            return result;
        }

        // 1. LOCAL DB EXISTENCE CHECK
        User user = userRepository.findByUserId(userId);
        if (user == null) {
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage(genericAuthError);
            log.warn("Login blocked: User {} not found in local DB.", maskedUserId);
            return result;
        }

        // Read from high-speed Jittered Caffeine Cache instead of hitting Oracle DB on every login
        LoginParam loginParam = loginParamCacheService.getCachedLoginParam();
        char activeMode = loginParam.getActiveLoginMode();

        // Audit prep
        LoginAttempt attempt = new LoginAttempt();
        attempt.setLoginMethod(determineMethodString(activeMode));
        attempt.setSuccess("N");
        attempt.setIpAddress(clientIp);
        attempt.setUserId(userId);

        result.setLoginMethod(activeMode);
        result.setOtpRequired("Y".equalsIgnoreCase(loginParam.getIsOtpEnabled()));

        UserRoles userRole = userRepository.getUserRole(userId);
        if (userRole == null) {
            attempt.setFailureReason("Role Mapping Missing");
            loginAttemptRepository.save(attempt);
            result.setValidCredentials(false);
            result.setAccountLocked(true);
            result.setMessage("Your account role is inactive. Please contact support.");
            return result;
        }

        result.setRoleStatus(userRole.getRoleStatus());
        result.setUserStatus(user.getAccountStatus());
        result.setPasswordLoginStatus(resolveLoginStatusFlag(user));

        // 2. GLOBAL ROLE & ACCOUNT CHECKS
        if (!Constants.ACTIVE.equalsIgnoreCase(userRole.getRoleStatus())) {
            attempt.setFailureReason("Role Inactive");
            loginAttemptRepository.save(attempt);
            result.setValidCredentials(false);
            result.setAccountLocked(true); // Triggers 403
            result.setMessage("Your account role is inactive. Please contact support.");
            return result;
        }

        if (!Constants.ACTIVE.equalsIgnoreCase(user.getAccountStatus())) {
            attempt.setFailureReason("User Inactive/Locked in DB");
            loginAttemptRepository.save(attempt);
            result.setValidCredentials(false);
            result.setAccountLocked(true); // Triggers 403
            result.setMessage("Your account is locked or inactive. Please contact support.");
            return result;
        }

        // 3. TIGHTLY SCOPED RSA DECRYPTION (Reject null/blank payloads before AD/DB checks)
        if (encryptedPassword == null || encryptedPassword.isBlank()) {
            log.warn("Login rejected for user {}: Empty password payload.", maskedUserId);
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage(genericAuthError);
            attempt.setFailureReason("Empty Password Payload");
            loginAttemptRepository.save(attempt);
            return result;
        }

        String rawPassword;
        try {
            rawPassword = KeyUtils.decryptRsaPassword(encryptedPassword, rsaPrivatePem);
        } catch (SecurityException e) {
            log.error("Login rejected for user {}: Payload decryption failed", maskedUserId);
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage("Security Error: Invalid encrypted payload.");
            attempt.setFailureReason("Payload Decryption Failed");
            loginAttemptRepository.save(attempt);
            return result;
        }

        if (rawPassword == null || rawPassword.isBlank()) {
            log.warn("Login rejected for user {}: Decrypted password is blank.", maskedUserId);
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage(genericAuthError);
            attempt.setFailureReason("Blank Password");
            loginAttemptRepository.save(attempt);
            return result;
        }

        // 4. BRANCHED AUTHENTICATION
        if (activeMode == Constants.LDAP) {
            // ============================================
            // MODE: LDAP
            // ============================================
            log.info("Processing LDAP Login for user: {}", maskedUserId);
            try {
                Boolean ldapSuccess = Mono.fromCallable(() -> adAuthenticationService.authenticate(userId, rawPassword))
                        .subscribeOn(ldapScheduler)
                        .block();

                if (Boolean.TRUE.equals(ldapSuccess)) {
                    handleSuccess(attempt, result, user, userRole);
                } else {
                    // AD rejected password. Do NOT increment local count.
                    attempt.setFailureReason("LDAP Authentication Failed");
                    result.setValidCredentials(false);
                    result.setAccountLocked(false);
                    result.setMessage(genericAuthError);
                }
            } catch (SecurityException se) {
                // Catches explicit Active Directory errors (e.g. data 775 - Account Locked)
                log.warn("LDAP Security Exception for {}: {}", maskedUserId, se.getMessage());
                attempt.setFailureReason(se.getMessage());
                result.setValidCredentials(false);
                result.setAccountLocked(se.getMessage().toLowerCase().contains("locked"));
                result.setMessage(se.getMessage());
            } catch (RuntimeException e) {
                log.error("LDAP Server Error for user {}: {}", maskedUserId, e.getMessage());
                attempt.setFailureReason("LDAP Server Down");
                result.setValidCredentials(false);
                result.setAccountLocked(false);
                result.setMessage("System Error: Unable to connect to Authentication Server. Please try again later.");
            }
        } else if (activeMode == Constants.PWD_MODE) {
            // ============================================
            // MODE: LOCAL PASSWORD (DB tracked limits)
            // ============================================
            if (Constants.INACTIVE.equalsIgnoreCase(user.getPasswordLogin())) {
                handleAccountLocked(attempt, result, user);
            } else {
                // Simply validate password. NO local expiration/1-month validity checks required here.
                passwordBasedLogin(rawPassword, attempt, result, user, loginParam);

//                // Expiry Check ONLY for local passwords
//                if (result.isValidCredentials()) {
//                    Timestamp setAt = user.getTempPasswordSetAt();
//                    boolean isPasswordValid = false;
//                    if (setAt != null) {
//                        LocalDateTime lastUpdate = setAt.toLocalDateTime();
//                        isPasswordValid = LocalDateTime.now().isBefore(lastUpdate.plusHours(loginParam.getPasswordValidity()));
//                    }
//                    if (!isPasswordValid) {
//                        result.setUpdatePassword(true); // Triggers 428 Precondition Required
//                        result.setMessage("Your password has expired. Please update it.");
//                    }
//                }
            }
        }

        loginAttemptRepository.save(attempt);
        return result;
    }


    /**
     * Password-based authentication flow that enforces wrong password limits and updates counters/flags.
     * 1. Increments count on failure.
     * 2. Calculates remaining attempts.
     * 3. Locks account immediately if limit reached.
     *
     * @param password     raw password from the request
     * @param loginAttempt login attempt entity to be updated with success/failure
     * @param userInfo     output DTO updated with validity and attempts left
     * @param user         the user entity being authenticated
     * @param loginParam   login parameter configuration (e.g., permitted attempts)
     */
    @Transactional
    @Override
    public void passwordBasedLogin(String password, LoginAttempt loginAttempt, UserDto userInfo,
                                   User user, LoginParam loginParam) {
        log.info("Password-based login for userId={}", maskUserIdForLog(user.getUserId()));

        if (Constants.INACTIVE.equalsIgnoreCase(user.getPasswordLogin())) {
            handleAccountLocked(loginAttempt, userInfo, user);
            return;
        }

        if (passwordEncoder.matches(password, user.getPasswordHash())) {
            UserRoles userRole = userRepository.getUserRole(user.getUserId());
            handleSuccess(loginAttempt, userInfo, user, userRole);
        } else {
            handleFailure(loginAttempt, userInfo, user, loginParam, "Wrong Password");
        }
    }

    /**
     * Produces a human-readable message describing a blocked login due to {@code status} of a given {@code type}.
     *
     * @param status status string (e.g., ACTIVE/INACTIVE/LOCKED)
     * @param type   subject type (e.g., "user", "role")
     * @return formatted message
     */
    @Override
    public String generateStatusMessage(String status, String type) {
        return String.format("Trying to login with a %s %s", status, type);
    }

    /**
     * Checks the status and requirements for a user attempting to log in (without performing login).
     *
     * @param userId the user identifier
     * @return {@link VerifyUserDTO} describing status, password update requirements, and messages
     */
    @Transactional(readOnly = true)
    public VerifyUserDTO checkUser(String userId) {
        final String cleanUserId = sanitizeAndValidateUserId(userId);
        VerifyUserDTO out = new VerifyUserDTO();
        out.setUserId(cleanUserId);

        if (cleanUserId.isEmpty()) {
            out.setUserCheck(false);
            out.setUserStatus(Constants.INVALID);
            out.setMessage("Invalid credentials. Please check your User ID or Password.");
            return out;
        }

        User user = userRepository.findByUserId(cleanUserId);
        LoginParam loginParam = loginParamCacheService.getCachedLoginParam();
        out.setLoginMethod(loginParam.getActiveLoginMode());


        if (user == null) {
            out.setUserCheck(false);
            out.setUserStatus(Constants.INVALID);
            out.setMessage("Invalid credentials. Please check your User ID or Password.");
            return out;
        }

        if (Constants.ACTIVE.equalsIgnoreCase(user.getAccountStatus())) {
            Timestamp setAt = user.getTempPasswordSetAt();
            boolean isPasswordValid = false;

            // Validate password expiration only for Password Mode
            if (loginParam.getActiveLoginMode() == Constants.PWD_MODE && setAt != null) {
                LocalDateTime lastUpdate = setAt.toLocalDateTime();
                isPasswordValid = LocalDateTime.now()
                        .isBefore(lastUpdate.plusHours(loginParam.getPasswordValidity()));
            } else {
                // For LDAP/SSO, we rely on their policies, so treat local validity as true
                isPasswordValid = true;
            }

            UserRoles userRole = userRepository.getUserRole(cleanUserId);
            if (userRole != null) {
                out.setRoleStatus(userRole.getRoleStatus());
            }

            // Logic: Update Password only needed if Mode is Password AND (Password is null OR Expired)
            boolean updateNeeded = (loginParam.getActiveLoginMode() == Constants.PWD_MODE)
                    && (user.getPasswordHash() == null || !isPasswordValid);

            out.setUpdatePassword(updateNeeded);
            out.setUserStatus(Constants.ACTIVE);
            out.setMessage(Constants.ACTIVE_USER);
            out.setPasswordLoginStatus(resolveLoginStatusFlag(user));
        } else {
            String accountStatus = user.getAccountStatus();
            out.setUserCheck(true);
            out.setUserStatus(accountStatus);
            out.setMessage(
                    accountStatus.equalsIgnoreCase("locked") ? "Your account is locked. Please contact support."
                            : accountStatus.equalsIgnoreCase("inactive") ? "Inactive User" : "Verification Pending"
            );
        }

        return out;
    }

    /**
     * Updates the user's password hash and resets the temporary password timestamp.
     *
     * @param userCredentials input DTO with {@code userId} and new raw {@code password}
     * @return {@link UpdatePasswordDTO} indicating success and message; sensitive fields are cleared
     */
    @Transactional
    public UpdatePasswordDTO updatePassword(UpdatePasswordDTO userCredentials) {
        final String userId = sanitizeAndValidateUserId(userCredentials.getUserId());
        final String maskedUserId = maskUserIdForLog(userId);
        final String encryptedPassword = userCredentials.getPassword();

        // Fortify Fix: Use null instead of "" to avoid 'Password Management: Empty Password'
        userCredentials.setUpdateFlag(false);
        userCredentials.setPassword(null);
        userCredentials.setOtp(null);

        if (userId.isEmpty()) {
            userCredentials.setMessage("Invalid user id");
            return userCredentials;
        }

        if (encryptedPassword == null || encryptedPassword.isBlank()) {
            userCredentials.setMessage("Password must not be blank");
            return userCredentials;
        }

        try {
            LoginParam loginParam = loginParamCacheService.getCachedLoginParam();
            if (loginParam.getActiveLoginMode() != Constants.PWD_MODE) {
                userCredentials.setMessage("Password update is not permitted in the current authentication mode.");
                return userCredentials;
            }

            User user = userRepository.findByUserId(userId);
            if (user == null || !Constants.ACTIVE.equalsIgnoreCase(user.getAccountStatus())) {
                userCredentials.setMessage("Invalid user id");
                return userCredentials;
            }

            String rawPassword;
            try {
                rawPassword = KeyUtils.decryptRsaPassword(encryptedPassword, rsaPrivatePem);
            } catch (SecurityException e) {
                log.error("Update password rejected for user {}: Payload decryption failed", maskedUserId);
                userCredentials.setMessage("Security Error: Invalid encrypted payload");
                return userCredentials;
            }

            if (rawPassword == null || rawPassword.isBlank()) {
                userCredentials.setMessage("Password must not be blank");
                return userCredentials;
            }

            String passwordHash = passwordEncoder.encode(rawPassword);
            user.setPasswordHash(passwordHash);
            user.setTempPasswordSetAt(Timestamp.valueOf(LocalDateTime.now()));
            userRepository.save(user);

            userCredentials.setMessage("User password successfully updated");
            userCredentials.setUpdateFlag(true);

        } catch (DataIntegrityViolationException e) {
            log.warn("Data integrity violation while updating password for userId={}", maskedUserId, e);
            userCredentials.setMessage("Failed to change password, please try again");
        } catch (ObjectOptimisticLockingFailureException e) {
            log.warn("Optimistic locking failure while updating password for userId={}", maskedUserId, e);
            userCredentials.setMessage("The user data was modified by another process, please retry");
        } catch (JpaSystemException e) {
            log.error("JPA system error while updating password for userId={}", maskedUserId, e);
            userCredentials.setMessage("A database error occurred, please try again later");
        }

        return userCredentials;
    }


    // =========================================================================================
    //                           NEW OTP LIFECYCLE METHODS
    // =========================================================================================

    @Override
    public Mono<OtpInitiatedResponseDTO> initiateOtpPhase(UserDto userDto) {
        UserTokenDataDto tokenData = userDto.getUser();
        final String maskedUserId = maskUserIdForLog(userDto.getUserId());

        // 1. STRICT CONTACT VALIDATION & FAIL-FAST BARRIER (M1 Indian Mobile + @sbi.co.in Email)
        ValidatedContacts contacts = resolveValidatedContacts(tokenData, userDto.getUserId());

        if (!contacts.hasMobile() && !contacts.hasEmail()) {
            log.error("Login halted for user {}: No valid registered mobile or @sbi.co.in email found.",
                    maskedUserId);
            return Mono.error(new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "OTP cannot be sent: No valid mobile number or email address is mapped with User ID."
            ));
        }

        // 2. PREPARE TRANSACTION, NAME & MASKED MESSAGE
        String txId = UUID.randomUUID().toString();
        String plainOtp = generateSecureOtp();
        String fName = extractSafeFirstName(tokenData);
        String mName = (tokenData != null && tokenData.getMiddleName() != null) ? tokenData.getMiddleName().trim() : null;
        String lName = (tokenData != null && tokenData.getLastName() != null) ? tokenData.getLastName().trim() : null;

        String fullUserName = Stream.of(fName, mName, lName)
                .filter(s -> s != null && !s.isBlank())
                .collect(Collectors.joining(" "));

        final String finalMessage = buildOtpDispatchMessage(contacts, false);

        // 3. THE SAGA PIPELINE (Validate User Cooldown & Quota -> Save State -> Always Dispatch Fresh OTP)
        return otpSessionService.initiateUserOtpSession(txId, userDto.getUserId(), plainOtp)
                .flatMap(initResult -> {
                    OtpInitiatedResponseDTO responseDto = OtpInitiatedResponseDTO.builder()
                            .transactionId(txId)
                            .maskedMobile(contacts.maskedMobile())
                            .maskedEmail(contacts.maskedEmail())
                            .expiresInSeconds(initResult.expiresInSeconds())
                            .resendCooldownSeconds(initResult.resendCooldownSeconds())
                            .resendsRemaining(initResult.resendsRemaining())
                            .otpScreenTimeoutMin(initResult.otpScreenTimeoutMin())
                            .screenTimeoutSeconds(initResult.otpScreenTimeoutMin() * 60)
                            .userId(userDto.getUserId())
                            .userName(fullUserName)
                            .firstName(fName)
                            .middleName(mName)
                            .lastName(lName)
                            .message(finalMessage)
                            .build();

                    return otpKafkaProducer.publishOtpEvent(
                                    txId, contacts.mobile(), contacts.email(), plainOtp, fName, contacts.activeChannels())
                            .thenReturn(responseDto)
                            .onErrorResume(error -> {
                                log.error("Infrastructure failure during OTP dispatch for txId={}. Rolling back Redis state.",
                                        LoginUtility.sanitizeLog(txId), error);

                                return otpSessionService.rollbackInitialOtpState(txId, userDto.getUserId())
                                        .then(Mono.error(new ResponseStatusException(
                                                HttpStatus.SERVICE_UNAVAILABLE,
                                                "Unable to reach the SMS/email provider. Please try again after some time."
                                        )));
                            });
                });
    }


    @Override
    public Mono<UserDto> verifyOtpAndGetUser(VerifyOtpRequestDTO requestDto) {
        return Mono.fromCallable(() -> resolveAndValidateOtp(requestDto.getOtp()))
                .subscribeOn(Schedulers.boundedElastic())
                .flatMap(plainOtp -> otpSessionService.verifyOtp(requestDto.getTransactionId(), plainOtp))
                .flatMap(userId -> Mono.fromCallable(() -> recordMfaLoginSuccessAndGetProfile(userId))
                        .subscribeOn(Schedulers.boundedElastic()));
    }

    /**
     * Updates USERS.LAST_LOGIN_AT upon successful MFA (OTP) verification
     * and returns the populated UserDto for JWE token generation.
     */
    @Transactional
    protected UserDto recordMfaLoginSuccessAndGetProfile(String userId) {
        final String cleanUserId = sanitizeAndValidateUserId(userId);
        if (cleanUserId.isEmpty()) {
            throw new IllegalStateException("Invalid userId post OTP verification");
        }

        User user = userRepository.findByUserId(cleanUserId);
        UserRoles userRole = userRepository.getUserRole(cleanUserId);

        if (user == null || userRole == null) {
            throw new IllegalStateException("User or Role missing post OTP verification");
        }

        // Update LAST_LOGIN_AT now that Factor 2 (OTP) is verified
        Timestamp now = Timestamp.valueOf(LocalDateTime.now());
        user.setLastLoginAt(now);
        userRepository.save(user);

        UserDto userDto = new UserDto();
        userDto.setUserId(user.getUserId());
        userDto.setLastLoginAt(now);
        userDto.setUserStatus(resolveLoginStatusFlag(user));
        userDto.setPasswordLoginStatus(resolveLoginStatusFlag(user));
        userDto.setValidCredentials(true);
        userDto.setUser(initializeTokenData(user, userRole));
        return userDto;
    }

    /**
     * Backward-compatible OTP resolver:
     * 1. If the input is already a 6-digit numeric string, returns it directly.
     * 2. If the input is an RSA-OAEP encrypted Base64 payload (> 64 chars), decrypts it and validates 6 digits.
     * 3. Otherwise, throws 400 Bad Request with the exact Table 2.4 message.
     */
    private String resolveAndValidateOtp(String incomingOtp) {
        String trimmed = incomingOtp != null ? incomingOtp.trim() : "";

        // Path 1: Plain-text 6-digit numeric OTP (Backward Compatible)
        if (SIX_DIGIT_OTP_PATTERN.matcher(trimmed).matches()) {
            return trimmed;
        }

        // Path 2: RSA-OAEP Encrypted Base64 OTP from Frontend
        if (trimmed.length() > 64) {
            try {
                String decrypted = KeyUtils.decryptRsaPassword(trimmed, rsaPrivatePem);
                if (decrypted != null && SIX_DIGIT_OTP_PATTERN.matcher(decrypted.trim()).matches()) {
                    return decrypted.trim();
                }
            } catch (SecurityException e) {
                log.warn("OTP RSA decryption failed: Invalid encrypted OTP payload.");
            }
        }

        throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Please enter a valid 6-digit numeric code."
        );
    }

    @Override
    public Mono<OtpResendResponseDTO> resendOtp(ResendOtpRequestDTO requestDto, String clientIp) {
        String txId = requestDto.getTransactionId();
        LoginParam params = loginParamCacheService.getCachedLoginParam();
        final int cooldownSeconds = params.getSafeOtpResendCooldownSec();
        final int expirySeconds = params.getSafeOtpValidityMin() * 60;
        final int screenTimeoutMin = params.getSafeOtpScreenTimeoutMin();

        return otpSessionService.checkIpRateLimit(clientIp)
                .then(otpSessionService.processResend(txId, generateSecureOtp()))
                .flatMap(tuple -> {

                    String plainOtp = tuple.getT1();
                    String userId = tuple.getT2();
                    int remaining = tuple.getT3();
                    final String maskedUserId = maskUserIdForLog(userId);

                    return Mono.fromCallable(() -> getUserProfile(userId))
                            .subscribeOn(Schedulers.boundedElastic())
                            .switchIfEmpty(otpSessionService.rollbackResendState(txId, userId)
                                    .then(Mono.error(new ResponseStatusException(
                                            HttpStatus.UNAUTHORIZED,
                                            "Your session has timed out. Please log in again."
                                    ))))
                            .flatMap(userDto -> {

                                UserTokenDataDto tokenData = userDto.getUser();
                                ValidatedContacts contacts = resolveValidatedContacts(tokenData, userId);

                                if (!contacts.hasMobile() && !contacts.hasEmail()) {
                                    log.error("OTP Resend halted for user {}: No valid registered mobile or @sbi.co.in email found.",
                                            maskedUserId);
                                    return otpSessionService.rollbackResendState(txId, userId)
                                            .then(Mono.error(new ResponseStatusException(
                                                    HttpStatus.BAD_REQUEST,
                                                    "OTP cannot be sent: No valid mobile number or email address is mapped with User ID."
                                            )));
                                }

                                String fName = extractSafeFirstName(tokenData);
                                final String finalMessage = buildOtpDispatchMessage(contacts, true);

                                return otpKafkaProducer.publishOtpEvent(
                                                txId, contacts.mobile(), contacts.email(), plainOtp, fName, contacts.activeChannels())
                                        .thenReturn(OtpResendResponseDTO.builder()
                                                .expiresInSeconds(expirySeconds)
                                                .resendCooldownSeconds(cooldownSeconds)
                                                .resendsRemaining(remaining)
                                                .otpScreenTimeoutMin(screenTimeoutMin)
                                                .screenTimeoutSeconds(screenTimeoutMin * 60)
                                                .message(finalMessage)
                                                .build())
                                        .onErrorResume(error -> {
                                            log.error("Infrastructure failure during OTP resend for txId={}. Rolling back resend state.",
                                                    LoginUtility.sanitizeLog(txId), error);
                                            return otpSessionService.rollbackResendState(txId, userId)
                                                    .then(Mono.error(new ResponseStatusException(
                                                            HttpStatus.SERVICE_UNAVAILABLE,
                                                            "Unable to reach the SMS/email provider. Please try again after some time."
                                                    )));
                                        });
                            });
                });
    }


    // =========================================================================================
    //                                   HELPERS
    // =========================================================================================

    /**
     * Initializes the token-visible user data embedded/returned alongside the JWT.
     * Fetches branch and circle mapping dynamically.
     *
     * @param user     the user entity
     * @param userRole the role mapping for the user
     * @return user token DTO with non-sensitive fields
     */
    private UserTokenDataDto initializeTokenData(User user, UserRoles userRole) {
        UserTokenDataDto tokenData = new UserTokenDataDto();
        tokenData.setFirstName(user.getFirstName());
        tokenData.setMiddleName(user.getMiddleName());
        tokenData.setLastName(user.getLastName());
        tokenData.setPhoneNumber(user.getPhoneNumber());
        tokenData.setUserId(user.getUserId());
        tokenData.setBranch(user.getBranch());
        tokenData.setEmail(user.getEmail());

        if (userRole != null) {
            tokenData.setRole(userRole.getRole());
            tokenData.setRoleName(userRole.getRoleName());
            tokenData.setRoleDescription(userRole.getRoleDescription());
            tokenData.setRoleAccess(userRole.getRoleAccess());
            tokenData.setAccessName(userRole.getAccessName());
            tokenData.setAccessDescription(userRole.getAccessDescription());
        }

        // Guard against unset/invalid branch codes (<= 0) to prevent DB queries and cache pollution
        BranchCircleProjection bcInfo = null;
        String branchCodeStr = null;
        if (user.getBranch() > 0) {
            branchCodeStr = String.format("%05d", user.getBranch());
            bcInfo = loginParamCacheService.getCachedBranchCircle(
                    branchCodeStr,
                    branchRepository::findBranchAndCircleDetails
            );
        }

        if (bcInfo != null) {
            tokenData.setBranchName(bcInfo.getBranchName());
            tokenData.setCity(bcInfo.getCity());
            tokenData.setAddress(bcInfo.getAddress());
            tokenData.setPincode(bcInfo.getPincode());
            tokenData.setNmrCode(bcInfo.getNmrCode());
            tokenData.setBranchStatus(bcInfo.getBranchStatus());
            tokenData.setBranchType(bcInfo.getBranchType());
            tokenData.setCircleCode(bcInfo.getCircleCode());
            tokenData.setCircleName(bcInfo.getCircleName());
            tokenData.setZoneCode(bcInfo.getZoneCode());
            tokenData.setZoneName(bcInfo.getZoneName());
            tokenData.setCircleBranch(bcInfo.getCircleBranch());
            tokenData.setStateName(bcInfo.getStateName());
            tokenData.setStateCode(bcInfo.getStateCode());

            boolean isCircle = branchCodeStr.equals(bcInfo.getCircleBranch());
            tokenData.setIsCircle(isCircle);
        } else {
            tokenData.setIsCircle(false);
            log.warn("Branch details not found in BRANCH_MASTER for branch code: {}",
                    LoginUtility.sanitizeLog(branchCodeStr != null ? branchCodeStr : String.valueOf(user.getBranch())));
        }

        return tokenData;
    }


    /**
     * Retrieves the full user profile for Token Refresh.
     * Uses the exact same structure as verifyUserCredentials to ensure token claims are identical.
     */
    @Override
    @Transactional(readOnly = true)
    public UserDto getUserProfile(String userId) {
        final String cleanUserId = sanitizeAndValidateUserId(userId);
        if (cleanUserId.isEmpty()) {
            return null;
        }
        User user = userRepository.findByUserId(cleanUserId);
        UserRoles userRole = userRepository.getUserRole(cleanUserId);

        if (user == null || userRole == null) {
            return null;
        }

        UserDto userDto = new UserDto();
        userDto.setUserId(user.getUserId());
        userDto.setUserStatus(resolveLoginStatusFlag(user));
        userDto.setPasswordLoginStatus(resolveLoginStatusFlag(user));
        userDto.setUser(initializeTokenData(user, userRole));
        return userDto;
    }

    /**
     * Fortify Taint Validation & Canonicalization Barrier for Database Primary/Foreign Key lookups.
     * Validates length and character set, then reconstructs the canonical String strictly from
     * the compile-time constant {@code ALLOWED_USER_ID_CHARS} so raw web input cannot propagate
     * untrusted taint into persistence queries.
     */
    private String sanitizeAndValidateUserId(String rawUserId) {
        if (rawUserId == null) {
            return "";
        }
        String trimmed = rawUserId.trim().toLowerCase(Locale.ROOT);
        if (!SAFE_USER_ID_PATTERN.matcher(trimmed).matches()) {
            log.warn("Rejected malformed userId input.");
            return "";
        }
        StringBuilder canonical = new StringBuilder(trimmed.length());
        for (int i = 0; i < trimmed.length(); i++) {
            int allowedIndex = ALLOWED_USER_ID_CHARS.indexOf(trimmed.charAt(i));
            if (allowedIndex < 0) {
                return "";
            }
            canonical.append(ALLOWED_USER_ID_CHARS.charAt(allowedIndex));
        }
        return canonical.toString();
    }

    /**
     * Maps {@link User#getPasswordLogin()} to normalized constant values so entity field taint
     * does not propagate onto outbound DTOs.
     */
    private String resolveLoginStatusFlag(User user) {
        return Constants.ACTIVE.equalsIgnoreCase(user.getPasswordLogin())
                ? Constants.ACTIVE
                : Constants.INACTIVE;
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

    private String determineMethodString(char mode) {
        if (mode == Constants.LDAP) return "LDAP";
        if (mode == Constants.PWD_MODE) return Constants.PASSWORD_BASED_LOGIN;
        return Constants.SSO_BASED_LOGIN;
    }

    private void handleAccountLocked(LoginAttempt attempt, UserDto result, User user) {
        result.setValidCredentials(false);
        result.setPasswordLoginStatus(resolveLoginStatusFlag(user));
        result.setMessage("Your account is locked due to multiple failed attempts.");

        if (Constants.INACTIVE.equalsIgnoreCase(user.getPasswordLogin())) {
            result.setAttemptsLeft(0);
            attempt.setFailureReason("Account Locked (Pre-check)");
        } else {
            result.setMessage("Password login is disabled.");
            attempt.setFailureReason("Password login disabled");
        }
    }

    private void handleSuccess(LoginAttempt attempt, UserDto result, User user, UserRoles userRole) {
        attempt.setSuccess("Y");
        attempt.setFailureReason("Success");
        result.setValidCredentials(true);
        result.setMessage("Login Successful");

        boolean shouldSaveUser = false;

        // 1. Reset wrong password count on successful credential validation
        if (user.getUserWrongPasswordCount() > 0) {
            user.setUserWrongPasswordCount(0);
            shouldSaveUser = true;
        }

        // 2. If MFA is disabled (Direct Login), record LAST_LOGIN_AT immediately.
        // If MFA is enabled, LAST_LOGIN_AT will be recorded only after OTP verification succeeds.
        if (!result.isOtpRequired()) {
            Timestamp now = Timestamp.valueOf(LocalDateTime.now());
            user.setLastLoginAt(now);
            result.setLastLoginAt(now);
            shouldSaveUser = true;
        }

        if (shouldSaveUser) {
            userRepository.save(user);
        }

        log.info("Credentials validated for userId={}", maskUserIdForLog(user.getUserId()));

        UserTokenDataDto tokenData = initializeTokenData(user, userRole);
        result.setUser(tokenData);
    }


    private void handleFailure(LoginAttempt attempt, UserDto userInfo, User user, LoginParam loginParam, String reason) {
        log.warn("Login failed for user {}: {}", maskUserIdForLog(user.getUserId()), LoginUtility.sanitizeLog(reason));
        attempt.setSuccess("N");

        int currentFailedCount = user.getUserWrongPasswordCount();
        int maxAllowed = loginParam.getWrongPasswordAttempts();
        int newFailedCount = currentFailedCount + 1;

        user.setUserWrongPasswordCount(newFailedCount);
        userInfo.setValidCredentials(false);

        if (newFailedCount >= maxAllowed) {
            user.setPasswordLogin(Constants.INACTIVE);
            attempt.setFailureReason(reason + " -> Account Locked");
            userInfo.setMessage("Your account has been locked due to multiple unsuccessful login attempts.");
            userInfo.setPasswordLoginStatus(Constants.INACTIVE);
            userInfo.setAttemptsLeft(0);
        } else {
            int remaining = maxAllowed - newFailedCount;
            attempt.setFailureReason(reason);
            if (remaining > 1) {
                userInfo.setMessage("Invalid User ID or Password. Please check and try again.");
            } else {
                userInfo.setMessage("Invalid User ID or Password. Final attempt before lock.");
            }
            userInfo.setAttemptsLeft(remaining);
        }
        userRepository.save(user);
    }


    // =========================================================================================
    //                                OTP Format Utilities
    // =========================================================================================

    private String generateSecureOtp() {
        int otp = 100000 + SECURE_RANDOM.nextInt(900000);
        return String.valueOf(otp);
    }

    /**
     * Validates and normalizes mobile (Option M1 Indian 10-digit, no repeated digits)
     * and email (strictly @sbi.co.in domain) before OTP channel routing and masking.
     */
    private ValidatedContacts resolveValidatedContacts(UserTokenDataDto tokenData, String userId) {
        String rawMobile = (tokenData != null && tokenData.getPhoneNumber() != null)
                ? tokenData.getPhoneNumber().trim()
                : "";
        String rawEmail = (tokenData != null && tokenData.getEmail() != null)
                ? tokenData.getEmail().trim()
                : "";

        String validMobile = LoginUtility.normalizeAndValidateMobile(rawMobile);
        String validEmail = LoginUtility.normalizeAndValidateEmail(rawEmail);

        boolean hasMobile = !validMobile.isEmpty();
        boolean hasEmail = !validEmail.isEmpty();

        final String maskedUserId = maskUserIdForLog(userId);

        // Log operational warnings when DB contains non-empty but malformed/unauthorized contact data (no PII logged)
        if (!rawMobile.isEmpty() && !hasMobile) {
            log.warn("Invalid mobile number in DB ignored for user={}: length={}",
                    maskedUserId, rawMobile.length());
        }
        if (!rawEmail.isEmpty() && !hasEmail) {
            log.warn("Invalid or non-SBI email in DB ignored for user={}",
                    maskedUserId);
        }

        List<String> activeChannels = new ArrayList<>(2);
        if (hasMobile) activeChannels.add("SMS");
        if (hasEmail) activeChannels.add("EMAIL");

        String maskedMobile = hasMobile ? LoginUtility.maskMobile(validMobile) : "Not Registered";
        String maskedEmail = hasEmail ? LoginUtility.maskEmail(validEmail) : "Not Registered";

        return new ValidatedContacts(
                validMobile,
                validEmail,
                hasMobile,
                hasEmail,
                maskedMobile,
                maskedEmail,
                activeChannels
        );
    }

    private String extractSafeFirstName(UserTokenDataDto tokenData) {
        return (tokenData != null && tokenData.getFirstName() != null && !tokenData.getFirstName().isBlank())
                ? tokenData.getFirstName().trim()
                : "User";
    }

    private String buildOtpDispatchMessage(ValidatedContacts contacts, boolean isResend) {
        String prefix = isResend ? "New OTP sent to " : "OTP sent to ";
        if (contacts.hasMobile() && contacts.hasEmail()) {
            return prefix + contacts.maskedMobile() + " and " + contacts.maskedEmail();
        } else if (contacts.hasMobile()) {
            return prefix + contacts.maskedMobile();
        } else {
            return prefix + contacts.maskedEmail();
        }
    }

    private record ValidatedContacts(
            String mobile,
            String email,
            boolean hasMobile,
            boolean hasEmail,
            String maskedMobile,
            String maskedEmail,
            List<String> activeChannels
    ) {
    }
}