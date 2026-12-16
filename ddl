Privacy Violation (8 issues)
Abstract
Mishandling private information, such as customer passwords or social security numbers, can compromise user
privacy and is often illegal.
Explanation
Privacy violations occur when: 1. Private user information enters the program. 2. The data is written to an external
location, such as the console, file system, or network. Example 1: The following code contains a logging statement
that tracks the records added to a database by storing the contents in a log file.
pass = getPassword();
...
dbmsLog.println(id+":"+pass+":"+type+":"+tstamp);
The code in Example 1 logs a plain text password to the file system. Although many developers trust the file
system as a safe storage location for data, it should not be trusted implicitly, particularly when privacy is a concern.
Privacy is one of the biggest concerns in the mobile world for a couple of reasons. One of them is a much higher
chance of device loss. The other has to do with inter-process communication between mobile applications. With
mobile platforms, applications are downloaded from various sources and are run alongside each other on the same
device. The likelihood of running a piece of malware next to a banking application is high, which is why application
authors need to be careful about what information they include in messages addressed to other applications running on
the device. Sensitive information should never be part of inter-process communication between mobile applications.
Example 2: The following code reads username and password for a given site from an Android WebView store and
broadcasts them to all the registered receivers.
...
webview.setWebViewClient(new WebViewClient() {
 public void onReceivedHttpAuthRequest(WebView view,
 HttpAuthHandler handler, String host, String realm) {
 String[] credentials = view.getHttpAuthUsernamePassword(host, realm);
 String username = credentials[0];
 String password = credentials[1];
 Intent i = new Intent();
 i.setAction("SEND_CREDENTIALS");
 i.putExtra("username", username);
 i.putExtra("password", password);
 view.getContext().sendBroadcast(i);
 }
});
...
This example demonstrates several problems. First of all, by default, WebView credentials are stored in plain text and
are not hashed. If a user has a rooted device (or uses an emulator), they can read stored passwords for given sites.
Second, plain text credentials are broadcast to all the registered receivers, which means that any receiver registered to
listen to intents with the SEND_CREDENTIALS action will receive the message. The broadcast is not even protected
with a permission to limit the number of recipients, although in this case we do not recommend using permissions as a
fix. Private data can enter a program in a variety of ways: - Directly from the user in the form of a password or
personal information - Accessed from a database or other data store by the application - Indirectly from a partner or
other third party Typically, in the context of the mobile environment, this private information includes (along with
passwords, SSNs, and other general personal information): - Location - Cell phone number - Serial numbers and
device IDs - Network Operator information - Voicemail information Sometimes data that is not labeled as private can
have a privacy implication in a different context. For example, student identification numbers are usually not
considered private because there is no explicit and publicly-available mapping to an individual student's personal
information. However, if a school generates identification numbers based on student social security numbers, then the
identification numbers should be considered private. Security and privacy concerns often seem to compete with each
other. From a security perspective, you should record all important operations so that any anomalous activity can later
be identified. However, when private data is involved, this practice can create risk. Although there are many ways in
which private data can be handled unsafely, a common risk stems from misplaced trust. Programmers often trust the
operating environment in which a program runs, and therefore believe that it is acceptable to store private information
on the file system, in the registry, or in other locally-controlled resources. However, even if access to certain resources
is restricted, this does not guarantee that the individuals who do have access can be trusted. For example, in 2004, an
unscrupulous employee at AOL sold approximately 92 million private customer email addresses to a spammer
marketing an offshore gambling web site [1]. In response to such high-profile exploits, the collection and management
of private data is becoming increasingly regulated. Depending on its location, the type of business it conducts, and the
nature of any private data it handles, an organization may be required to comply with one or more of the following
federal and state regulations: - Safe Harbor Privacy Framework [3] - Gramm-Leach Bliley Act (GLBA) [4] - Health
Insurance Portability and Accountability Act (HIPAA) [5] - California SB-1386 [6] Despite these regulations, privacy
violations continue to occur with alarming frequency.
Recommendation
When security and privacy demands clash, privacy should usually be given the higher priority. To accomplish this and
still maintain required security information, cleanse any private information before it exits the program. To enforce
good privacy management, develop and strictly adhere to internal privacy guidelines. The guidelines should
specifically describe how an application should handle private data. If your organization is regulated by federal or
state law, ensure that your privacy guidelines are sufficiently strenuous to meet the legal requirements. Even if your
organization is not regulated, you must protect private information or risk losing customer confidence. The best policy
with respect to private data is to minimize its exposure. Applications, processes, and employees should not be granted
access to any private data unless the access is required for the tasks that they are to perform. Just as the principle of
least privilege dictates that no operation should be performed with more than the necessary privileges, access to
private data should be restricted to the smallest possible group. For mobile applications, make sure they never
communicate any sensitive data to other applications running on the device. When private data needs to be stored, it
should always be encrypted. For Android, as well as any other platform that uses SQLite database, SQLCipher is a
good alternative. SQLCipher is an extension to the SQLite database that provides transparent 256-bit AES encryption
of database files. Thus, credentials can be stored in an encrypted database. Example 3: The following code
demonstrates how to integrate SQLCipher into an Android application after downloading the necessary binaries, and
store credentials into the database file.
import net.sqlcipher.database.SQLiteDatabase;
...
 SQLiteDatabase.loadLibs(this);
 File dbFile = getDatabasePath("credentials.db");
 dbFile.mkdirs();
 dbFile.delete();
 SQLiteDatabase db = SQLiteDatabase.openOrCreateDatabase(dbFile,
"credentials", null);
 db.execSQL("create table credentials(u, p)");
 db.execSQL("insert into credentials(u, p) values(?, ?)", new Object[]
{username, password});
...
Note that references to android.database.sqlite.SQLiteDatabase are substituted with those of
net.sqlcipher.database.SQLiteDatabase. To enable encryption on the WebView store, you must
recompile WebKit with the sqlcipher.so library. Example 4: The following code reads username and password
for a given site from an Android WebView store and instead of broadcasting them to all the registered receivers, it
only broadcasts internally so that the broadcast is only seen by other parts of the same application.
...
webview.setWebViewClient(new WebViewClient() {
 public void onReceivedHttpAuthRequest(WebView view,
 HttpAuthHandler handler, String host, String realm) {
 String[] credentials = view.getHttpAuthUsernamePassword(host, realm);
 String username = credentials[0];
 String password = credentials[1];
 Intent i = new Intent();
 i.setAction("SEND_CREDENTIALS");
 i.putExtra("username", username);
 i.putExtra("password", password);
 LocalBroadcastManager.getInstance(view.getContext()).sendBroadcast(i);
 }
});
...
Issue Summary
Engine Breakdown
SCA WebInspect SecurityScope Total
Privacy Violation 8 0 0 8
Total 8 0 0 8
Privacy Violation Critical
Package: .com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 181 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Privacy Violation Critical
Package: .com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 181 (Privacy
Violation) Critical
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: apply()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:181
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
178 // Dynamic Routing based on MFA Flag
179 // =========================================================
180 if (user.isOtpRequired()) {
181 log.info("MFA Enabled: Routing user {} to OTP Phase.", LoginUtility.sanitizeLog(user.getUserId()));
182 return loginService.initiateOtpPhase(user)
183 .map(otpDto -> {
184 String msg = (otpDto.getMessage() != null && !otpDto.getMessage().isBlank())
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 191 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: apply()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:191
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
188 .body(ApiResponse.<OtpInitiatedResponseDTO>success(otpDto, msg));
189 });
190 } else {
191 log.info("MFA Disabled: Routing user {} to Direct Login.", LoginUtility.sanitizeLog(user.getUserId()));
192 return generateSessionAndTokens(user, response);
Privacy Violation Critical
Package: .com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 191 (Privacy
Violation) Critical
193 }
194 });
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 566 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: apply()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:566
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
563 return Mono.fromCallable(this::generateNewAesKey)
564 .flatMap(aesKey -> {
565 log.info("Attempting to write AES key to Redis. Key: '{}', TTL: {} seconds",
566 LoginUtility.sanitizeLog(redisKey), refreshTokenTtl);
567
568 return redisTemplate.opsForValue()
569 .set(redisKey, aesKey, Duration.ofSeconds(refreshTokenTtl))
Package: .com.fincore.gateway.Service
src/main/java/com/fincore/gateway/Service/OtpSessionService.java, line 126 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Privacy Violation Critical
Package: .com.fincore.gateway.Service
src/main/java/com/fincore/gateway/Service/OtpSessionService.java, line 126 (Privacy
Violation) Critical
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Sink Details
Sink: org.slf4j.Logger.warn()
Enclosing Method: apply()
File: src/main/java/com/fincore/gateway/Service/OtpSessionService.java:126
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
123 // Checked first so a user with 0 resends left gets "Maximum resend limit reached" immediately
124 if (hasActiveWindow && activeResendsInWindow >= maxResends) {
125 log.warn("Login OTP blocked for user={}: Sliding {}-min window full ({}/{} resends active).",
126 LoginUtility.sanitizeLog(cleanUserId), resendWindowMin, activeResendsInWindow, maxResends);
127 return Mono.error(new ResponseStatusException(
128 HttpStatus.BAD_REQUEST,
129 "Maximum resend limit reached. Kindly Wait."
Package: com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 443 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
Privacy Violation Critical
Package: com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 443 (Privacy
Violation) Critical
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: generateSessionAndTokens()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:443
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
440 * Generate Session and Tokens after successful logic pass for both /login and /verify-otp
441 */
442 private Mono<ResponseEntity<ApiResponse<?>>> generateSessionAndTokens(UserDto user, ServerHttpResponse response) {
443 log.info("Generating JWE Tokens for user {}.", LoginUtility.sanitizeLog(user.getUserId()));
444
445 // JWE CHANGE: Because JWE needs the encryption key first, we generate/fetch it before token creation.
446 return generateAndStoreAesKey(user.getUserId())
Package: com.fincore.gateway.Service
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 950 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Privacy Violation Critical
Package: com.fincore.gateway.Service
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 950 (Privacy
Violation) Critical
Sink Details
Sink: org.slf4j.Logger.warn()
Enclosing Method: resolveValidatedContacts()
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:950
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
947 }
948 if (!rawEmail.isEmpty() && !hasEmail) {
949 log.warn("Invalid or non-SBI email in DB ignored for user={}",
950 LoginUtility.sanitizeLog(userId));
951 }
952
953 List<String> activeChannels = new ArrayList<>(2);
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 946 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Sink Details
Sink: org.slf4j.Logger.warn()
Enclosing Method: resolveValidatedContacts()
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:946
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
943 // Log operational warnings when DB contains non-empty but malformed/unauthorized contact data (no PII logged)
944 if (!rawMobile.isEmpty() && !hasMobile) {
945 log.warn("Invalid mobile number in DB ignored for user={}: length={}",
946 LoginUtility.sanitizeLog(userId), rawMobile.length());
947 }

Privacy Violation Critical
Package: com.fincore.gateway.Service
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 946 (Privacy
Violation) Critical
948 if (!rawEmail.isEmpty() && !hasEmail) {
949 log.warn("Invalid or non-SBI email in DB ignored for user={}",
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 524 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read this.passwordLogin
From: com.fincore.gateway.model.User.getPasswordLogin
File: src/main/java/com/fincore/gateway/model/User.java:89
86
87 /** Indicates if password login is enabled or not. */
88 @Column(name = "PASSWORD_LOGIN")
89 private String passwordLogin;
90 }
91
92 undefined
Sink Details
Sink: org.slf4j.Logger.error()
Enclosing Method: initiateOtpPhase()
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:524
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
521
522 if (!contacts.hasMobile() && !contacts.hasEmail()) {
523 log.error("Login halted for user {}: No valid registered mobile or @sbi.co.in email found.",
524 LoginUtility.sanitizeLog(userDto.getUserId()));
525 return Mono.error(new ResponseStatusException(
526 HttpStatus.BAD_REQUEST,
527 "OTP cannot be sent: No valid mobile number or email address is mapped with User ID."

Results Outline
Access Control: Database (3 issues)
Abstract
Without proper access control, executing a SQL statement that contains a user-controlled primary key can allow an
attacker to view unauthorized records.
Explanation
Database access control errors occur when: 1. Data enters a program from an untrusted source. 2. The data is used to
specify the value of a primary key in a SQL query. Example 1: The following code uses a parameterized statement,
which escapes metacharacters and prevents SQL injection vulnerabilities, to construct and execute a SQL query that
searches for an invoice matching the specified identifier [1]. The identifier is selected from a list of all invoices
associated with the current authenticated user.
...
id = Integer.decode(request.getParameter("invoiceID"));
String query = "SELECT * FROM invoices WHERE id = ?";
PreparedStatement stmt = conn.prepareStatement(query);
stmt.setInt(1, id);
ResultSet results = stmt.execute();
...
The problem is that the developer has failed to consider all of the possible values of id. Although the interface
generates a list of invoice identifiers that belong to the current user, an attacker might bypass this interface to request
any desired invoice. Because the code in this example does not check to ensure that the user has permission to access
the requested invoice, it will display any invoice, even if it does not belong to the current user. Some think that in the
mobile world, classic web application vulnerabilities, such as database access control errors, do not make sense -- why
would the user attack themself? However, keep in mind that the essence of mobile platforms is applications that are
downloaded from various sources and run alongside each other on the same device. The likelihood of running a piece
of malware next to a banking application is high, which necessitates expanding the attack surface of mobile
applications to include inter-process communication. Example 2: The following code adapts Example 1 to the
Android platform.
...
 String id = this.getIntent().getExtras().getString("invoiceID");
 String query = "SELECT * FROM invoices WHERE id = ?";
 SQLiteDatabase db = this.openOrCreateDatabase("DB", MODE_PRIVATE,
null);
 Cursor c = db.rawQuery(query, new Object[]{id});
...
A number of modern web frameworks provide mechanisms to perform user input validation (including Struts and
Spring MVC). To highlight the unvalidated sources of input, Fortify Secure Coding Rulepacks dynamically reprioritize the issues Fortify Static Code Analyzer reports by lowering their probability of exploit and providing
pointers to the supporting evidence whenever the framework validation mechanism is in use. We refer to this feature
as Context-Sensitive Ranking. To further assist the Fortify user with the auditing process, the Fortify Software
Security Research group makes available the Data Validation project template that groups the issues into folders
based on the validation mechanism applied to their source of input.
Recommendation
Rather than relying on the presentation layer to restrict values submitted by the user, access control should be handled
by the application and database layers. Under no circumstances should a user be allowed to retrieve or modify a row
in the database without the appropriate permissions. Every query that accesses the database should enforce this policy,
which can often be accomplished by simply including the current authenticated username as part of the query. 
Example 3: The following code implements the same functionality as Example 1 but imposes an additional
constraint to verify that the invoice belongs to the currently authenticated user.
...
userName = ctx.getAuthenticatedUserName();
id = Integer.decode(request.getParameter("invoiceID"));
String query =
 "SELECT * FROM invoices WHERE id = ? AND user = ?";
PreparedStatement stmt = conn.prepareStatement(query);
stmt.setInt(1, id);
stmt.setString(2, userName);
ResultSet results = stmt.execute();
...
And here is an Android equivalent:
...
 PasswordAuthentication pa = authenticator.getPasswordAuthentication();
 String userName = pa.getUserName();
 String id = this.getIntent().getExtras().getString("invoiceID");
 String query = "SELECT * FROM invoices WHERE id = ? AND user = ?";
 SQLiteDatabase db = this.openOrCreateDatabase("DB", MODE_PRIVATE,
null);
 Cursor c = db.rawQuery(query, new Object[]{id, userName});
...
Issue Summary
Engine Breakdown
SCA WebInspect SecurityScope Total
Access Control: Database 3 0 0 3
Total 3 0 0 3
Access Control: Database High
URL: null
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 166 (Access
Control: Database) High
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Access Control: Database High
URL: null
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 166 (Access
Control: Database) High
Source Details
Source: login(2)
From: com.fincore.gateway.Controller.AuthController.login
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:117
URL: null
114 */
115 @PostMapping(value = "/login", produces = MediaType.APPLICATION_JSON_VALUE)
116 public Mono<ResponseEntity<ApiResponse<?>>> login(
117 ServerHttpRequest request, ServerHttpResponse response, @RequestBody @Valid UserDto payload) {
118 final String clientIp = LoginUtility.getClientIp(request);
119 log.info("Login request for user: {} from IP: {}", LoginUtility.sanitizeLog(payload.getUserId()),
LoginUtility.sanitizeLog(clientIp));
120
Sink Details
Sink: com.fincore.gateway.repository.UserRepository.findByUserId()
Enclosing Method: verifyUserCredentials()
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:166
Taint Flags: PRIMARY_KEY, WEB, XSS
163 String genericAuthError = "Invalid User ID or Password.";
164
165 // 1. LOCAL DB EXISTENCE CHECK
166 User user = userRepository.findByUserId(userId);
167 if (user == null) {
168 result.setValidCredentials(false);
169 result.setAccountLocked(false);
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 468 (Access
Control: Database) High
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: updatePassword(0)
From: com.fincore.gateway.Controller.AuthController.updatePassword
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:403
URL: null
400 //
===================================================================================
Access Control: Database High
URL: null
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 468 (Access
Control: Database) High
402 @PostMapping(value = "/update-password")
403 public Mono<ApiResponse<UpdatePasswordDTO>> updatePassword(@RequestBody @Valid
UpdatePasswordDTO dto) {
404 return Mono.fromCallable(() -> loginService.updatePassword(dto))
405 .subscribeOn(Schedulers.boundedElastic())
406 .map(result -> ApiResponse.success(result, result.getMessage()));
Sink Details
Sink: com.fincore.gateway.repository.UserRepository.findByUserId()
Enclosing Method: updatePassword()
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:468
Taint Flags: PRIMARY_KEY, WEB, XSS
465 return userCredentials;
466 }
467
468 User user = userRepository.findByUserId(userId);
469 if (user == null || !Constants.ACTIVE.equalsIgnoreCase(user.getAccountStatus())) {
470 userCredentials.setMessage("Invalid user id");
471 return userCredentials;
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 189 (Access
Control: Database) High
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: login(2)
From: com.fincore.gateway.Controller.AuthController.login
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:117
URL: null
114 */
115 @PostMapping(value = "/login", produces = MediaType.APPLICATION_JSON_VALUE)
116 public Mono<ResponseEntity<ApiResponse<?>>> login(
117 ServerHttpRequest request, ServerHttpResponse response, @RequestBody @Valid UserDto payload) {
118 final String clientIp = LoginUtility.getClientIp(request);
119 log.info("Login request for user: {} from IP: {}", LoginUtility.sanitizeLog(payload.getUserId()),
LoginUtility.sanitizeLog(clientIp));
Access Control: Database High
URL: null
src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java, line 189 (Access
Control: Database) High
Sink Details
Sink: com.fincore.gateway.repository.UserRepository.getUserRole()
Enclosing Method: verifyUserCredentials()
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:189
Taint Flags: PRIMARY_KEY, WEB, XSS
186 result.setLoginMethod(activeMode);
187 result.setOtpRequired("Y".equalsIgnoreCase(loginParam.getIsOtpEnabled()));
188
189 UserRoles userRole = userRepository.getUserRole(userId);
190 if (userRole == null) {
191 attempt.setFailureReason("Role Mapping Missing");
192 loginAttemptRepository.save(attempt);

AuthController
OtpSessionService
LoginServiceImpl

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
        log.info("Login request for user: {} from IP: {}", LoginUtility.sanitizeLog(payload.getUserId()), LoginUtility.sanitizeLog(clientIp));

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

                        log.warn("Login Failed for user: {}. Reason: {}", LoginUtility.sanitizeLog(payload.getUserId()), user.getMessage());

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
//                        log.info("Password expired for user {}", LoginUtility.sanitizeLog(user.getUserId()));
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
                        log.info("MFA Enabled: Routing user {} to OTP Phase.", LoginUtility.sanitizeLog(user.getUserId()));
                        return loginService.initiateOtpPhase(user)
                                .map(otpDto -> {
                                    String msg = (otpDto.getMessage() != null && !otpDto.getMessage().isBlank())
                                            ? otpDto.getMessage()
                                            : "OTP Sent to registered contacts.";
                                    return ResponseEntity.status(HttpStatus.ACCEPTED)
                                            .body(ApiResponse.<OtpInitiatedResponseDTO>success(otpDto, msg));
                                });
                    } else {
                        log.info("MFA Disabled: Routing user {} to Direct Login.", LoginUtility.sanitizeLog(user.getUserId()));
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
                    log.info("Refreshing Token for User: {}", LoginUtility.sanitizeLog(userId));

                    // Check Session in Redis
                    return redisTemplate.opsForValue().get(userKey)
                            .switchIfEmpty(Mono.defer(() -> {
                                log.warn("Redis returned EMPTY for key: {}. Session expired.", userKey);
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

                    log.info("Logout Processing for User: {} | JTI: {}", LoginUtility.sanitizeLog(userId), LoginUtility.sanitizeLog(incomingJti));

                    // 5. Blacklist the Token (Always blacklist the incoming token)
                    return validator.blacklistToken(incomingJti)
                            .then(redisTemplate.opsForValue().get(USER_PREFIX + userId))
                            .flatMap(activeJti -> {
                                // 6. Conditional Redis Cleanup
                                if (activeJti != null && activeJti.equals(incomingJti)) {
                                    // SCENARIO: Normal Logout. The session in Redis belongs to THIS token.
                                    log.info("Session MATCH. Deleting active session for user: {}", LoginUtility.sanitizeLog(userId));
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
    public Mono<ApiResponse<UpdatePasswordDTO>> updatePassword(@RequestBody @Valid UpdatePasswordDTO dto) {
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
        log.info("Generating JWE Tokens for user {}.", LoginUtility.sanitizeLog(user.getUserId()));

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
                                            .header("X-Payload-Key", aesKey)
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
                    log.info("Attempting to write AES key to Redis. Key: '{}', TTL: {} seconds",
                            LoginUtility.sanitizeLog(redisKey), refreshTokenTtl);

                    return redisTemplate.opsForValue()
                            .set(redisKey, aesKey, Duration.ofSeconds(refreshTokenTtl))
                            .doOnSuccess(success -> {
                                if (Boolean.TRUE.equals(success)) {
                                    log.info("SUCCESS: AES Key definitively written to Redis for User: {}", LoginUtility.sanitizeLog(cleanUserId));
                                } else {
                                    // If Redis returns false, the write was rejected (often due to TTL issues or cluster routing)
                                    log.warn("WARNING: Redis returned FALSE. The AES key was NOT saved for User: {}", LoginUtility.sanitizeLog(cleanUserId));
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
                    log.warn("AES key missing/evicted for user {} during refresh. Generating new fallback key.", LoginUtility.sanitizeLog(cleanUserId));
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

}

package com.fincore.gateway.Service;

import com.fincore.gateway.model.LoginParam;
import com.fincore.gateway.utility.LoginUtility;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import reactor.core.publisher.Mono;
import reactor.core.scheduler.Schedulers;
import reactor.util.function.Tuple3;
import reactor.util.function.Tuples;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * ============================================================================
 * OTP LIFECYCLE, SLIDING WINDOW & CONCURRENCY ENGINE
 * ============================================================================
 * All timers and limits are dynamically fetched from LoginParamCacheService:
 * - OTP Validity               : LOGIN_PARAM.OTP_VALIDITY (Default: 5 min)
 * - OTP Screen Idle Timeout    : LOGIN_PARAM.OTP_SCREEN_TIMEOUT_MIN (Default: 15 min)
 * - Max Wrong Attempts         : LOGIN_PARAM.OTP_MAX_ATTEMPTS (Default: 5)
 * - Resend Cooldown            : LOGIN_PARAM.OTP_RESEND_COOLDOWN_SEC (Default: 60 sec)
 * - Max Resend Count           : LOGIN_PARAM.OTP_MAX_RESENDS (Default: 3)
 * - Sliding Resend Window      : LOGIN_PARAM.OTP_RESEND_WINDOW_MIN (Default: 10 min)
 * <p>
 * REDIS KEYS ARCHITECTURE:
 * 1. OTP_ACTIVE_TX:USR:{userId} -> Active txId (TTL: 15m - Enforces 1 OTP session per user)
 * 2. OTP_COOLDOWN:USR:{userId}  -> "locked" (TTL: 60s - Enforces cooldown across Resend AND Back-to-Login)
 * 3. OTP_RESENDS:USR:{userId}   -> JSON { "initAtMs": 170..., "resends": [170..., 170...] }
 *                                  (TTL: 10m from latest action - Enforces true 10m sliding window)
 * 4. OTP_SESSION:{txId}         -> userId (TTL: 15m - Tracks overall OTP screen sliding idle timeout)
 * 5. OTP_TX:{txId}              -> { "userId": "...", "otpHash": "..." } (TTL: 5m - Active code)
 * 6. OTP_FAILURES:{txId}        -> Integer count (TTL: 5m)
 * 7. OTP_VERIFY_LOCK:{txId}     -> "verifying" (TTL: 10s - Prevents double-click race condition)
 * 8. RATE_LIMIT:OTP_REQ:IP:{ip} -> Integer count (TTL: 1h)
 * ============================================================================
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class OtpSessionService {

    private static final int MAX_HOURLY_IP_REQUESTS = 50;

    private final ReactiveStringRedisTemplate redis;
    private final PasswordEncoder passwordEncoder;
    private final ObjectMapper mapper;
    private final LoginParamCacheService loginParamCacheService;

    /**
     * Rate limits OTP requests by IP to prevent API abuse and SMS Toll Fraud.
     * Reserves HTTP 429 for true IP-level rate limiting.
     */
    public Mono<Void> checkIpRateLimit(String clientIp) {
        String key = "RATE_LIMIT:OTP_REQ:IP:" + clientIp;
        return redis.opsForValue().increment(key)
                .flatMap(count -> {
                    if (count == 1) {
                        return redis.expire(key, Duration.ofHours(1)).then();
                    } else if (count > MAX_HOURLY_IP_REQUESTS) {
                        log.warn("SECURITY ALERT: IP {} exceeded hourly OTP limit.", LoginUtility.sanitizeLog(clientIp));
                        return Mono.error(new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                                "Maximum resend limit reached. Kindly Wait."));
                    }
                    return Mono.empty();
                });
    }

    /**
     * Initiates a fresh OTP session on /login using a True 10-Minute Sliding Window:
     * 1. Evaluates the user's sliding 10-minute resend window [now - 10m, now].
     *    Any resend timestamp older than 10 minutes automatically drops out of the window.
     * 2. If all 3 resend slots in the current 10-minute window are occupied, blocks immediately
     *    on the Sign-In screen with 400 Bad Request ("Maximum resend limit reached. Kindly Wait.").
     * 3. Checks the 60-second cooldown BEFORE touching oldTxId (protecting an active Device 1 session).
     * 4. If allowed, evicts any previous abandoned OTP session (oldTxId) for this user, updates the
     *    sliding window timestamps, and saves the new OTP state.
     */
    public Mono<OtpSessionInitResult> initiateUserOtpSession(String newTxId, String userId, String newPlainOtp) {
        final String cleanUserId = userId.trim();
        final LoginParam params = loginParamCacheService.getCachedLoginParam();

        final int otpValidityMin = params.getSafeOtpValidityMin();
        final int cooldownSec = params.getSafeOtpResendCooldownSec();
        final int maxResends = params.getSafeOtpMaxResends();
        final int resendWindowMin = params.getSafeOtpResendWindowMin();
        final int screenTimeoutMin = params.getSafeOtpScreenTimeoutMin();

        final Duration cooldownDuration = Duration.ofSeconds(cooldownSec);
        final Duration resendWindowDuration = Duration.ofMinutes(resendWindowMin);
        final long windowMs = resendWindowDuration.toMillis();

        final String activeTxKey = "OTP_ACTIVE_TX:USR:" + cleanUserId;
        final String userCooldownKey = "OTP_COOLDOWN:USR:" + cleanUserId;
        final String userResendKey = "OTP_RESENDS:USR:" + cleanUserId;

        return Mono.zip(
                redis.opsForValue().get(activeTxKey).defaultIfEmpty(""),
                redis.getExpire(userCooldownKey).defaultIfEmpty(Duration.ZERO),
                redis.opsForValue().get(userResendKey).defaultIfEmpty("")
        ).flatMap(userState -> {
            final long nowMs = System.currentTimeMillis();
            final String oldTxId = userState.getT1();
            final long cooldownRemainingSec = Math.max(0, userState.getT2().getSeconds());
            final String rawResendState = userState.getT3();

            // Prune any resend timestamps older than (nowMs - 10 minutes)
            final ResendWindowState windowState = parseAndPruneWindowState(rawResendState, nowMs, windowMs);
            final boolean hasActiveWindow = windowState.initAtMs() > 0;
            final int activeResendsInWindow = windowState.resends().size();

            // 1. FAIL-FAST QUOTA CHECK: If all 3 slots in [now - 10m, now] are full, block immediately
            // Checked first so a user with 0 resends left gets "Maximum resend limit reached" immediately
            if (hasActiveWindow && activeResendsInWindow >= maxResends) {
                log.warn("Login OTP blocked for user={}: Sliding {}-min window full ({}/{} resends active).",
                        LoginUtility.sanitizeLog(cleanUserId), resendWindowMin, activeResendsInWindow, maxResends);
                return Mono.error(new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Maximum resend limit reached. Kindly Wait."
                ));
            }

            // 2. FAIL-FAST COOLDOWN CHECK: Block BEFORE touching oldTxId (Protects active Device 1 session)
            // Uses BAD_REQUEST (400) so Frontend global 429 interceptor does not show a duplicate snackbar
            if (cooldownRemainingSec > 0) {
                return Mono.error(new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Please wait " + cooldownRemainingSec + " seconds before requesting another code."
                ));
            }

            // 3. Acquire Atomic 60s User Cooldown Lock (SETNX prevents simultaneous 2-device race condition)
            return redis.opsForValue().setIfAbsent(userCooldownKey, "locked", cooldownDuration)
                    .flatMap(acquired -> {
                        if (!Boolean.TRUE.equals(acquired)) {
                            return redis.getExpire(userCooldownKey)
                                    .flatMap(ttl -> Mono.error(new ResponseStatusException(
                                            HttpStatus.BAD_REQUEST,
                                            "Please wait " + Math.max(1, ttl.getSeconds()) + " seconds before requesting another code."
                                    )));
                        }

                        // 4. Evict any previous abandoned OTP session for this user (Single Active Session enforcement)
                        Mono<Void> evictOldTx = oldTxId.isEmpty()
                                ? Mono.empty()
                                : Mono.when(
                                redis.delete("OTP_SESSION:" + oldTxId),
                                redis.delete("OTP_TX:" + oldTxId),
                                redis.delete("OTP_FAILURES:" + oldTxId),
                                redis.delete("OTP_VERIFY_LOCK:" + oldTxId)
                        ).doOnSuccess(v -> log.info("Evicted previous OTP txId={} for user={}",
                                LoginUtility.sanitizeLog(oldTxId), LoginUtility.sanitizeLog(cleanUserId)));

                        // 5. Update 10-Minute Sliding Resend Window State
                        final ResendWindowState updatedState;
                        final int remainingResends;

                        if (!hasActiveWindow) {
                            // First login in the rolling 10-minute window: 0 resends used, 3 remaining
                            updatedState = new ResendWindowState(nowMs, List.of());
                            remainingResends = maxResends;
                        } else {
                            // Re-login within an active 10-minute window: consumes 1 resend slot at nowMs
                            List<Long> updatedResends = new ArrayList<>(windowState.resends());
                            updatedResends.add(nowMs);
                            updatedState = new ResendWindowState(windowState.initAtMs(), updatedResends);
                            remainingResends = Math.max(0, maxResends - updatedResends.size());
                        }

                        String serializedState = serializeWindowState(updatedState);
                        log.info("Sliding Window OTP Init for user={}: activeResendsInLast{}m={}, resendsRemaining={}",
                                LoginUtility.sanitizeLog(cleanUserId), resendWindowMin,
                                updatedState.resends().size(), remainingResends);

                        return evictOldTx
                                .then(redis.opsForValue().set(userResendKey, serializedState, resendWindowDuration))
                                .then(saveOtpStateInternal(newTxId, cleanUserId, newPlainOtp, params))
                                .thenReturn(new OtpSessionInitResult(
                                        otpValidityMin * 60,
                                        cooldownSec,
                                        remainingResends,
                                        screenTimeoutMin
                                ));
                    });
        });
    }

    /**
     * Executes an OTP Resend on the OTP screen using the True 10-Minute Sliding Window.
     * - Evicts any resend timestamps older than 10 minutes [now - 10m, now].
     * - If < 3 resends exist in the last 10 minutes, records the new resend timestamp and dispatches.
     * - Refreshes the 15-minute sliding screen idle timeout on success.
     * Returns Tuple3 of (NewPlainOtp, UserId, RemainingResends).
     */
    public Mono<Tuple3<String, String, Integer>> processResend(String txId, String newPlainOtp) {
        final LoginParam params = loginParamCacheService.getCachedLoginParam();
        final int resendWindowMin = params.getSafeOtpResendWindowMin();
        final Duration cooldownDuration = Duration.ofSeconds(params.getSafeOtpResendCooldownSec());
        final Duration resendWindowDuration = Duration.ofMinutes(resendWindowMin);
        final long windowMs = resendWindowDuration.toMillis();
        final int maxResends = params.getSafeOtpMaxResends();

        final String sessionKey = "OTP_SESSION:" + txId;

        // 1. Check 15-Minute OTP Entry Screen Timeout
        return redis.opsForValue().get(sessionKey)
                .switchIfEmpty(Mono.error(new ResponseStatusException(
                        HttpStatus.UNAUTHORIZED,
                        "Your session has timed out. Please log in again."
                )))
                .flatMap(userId -> {
                    final String cleanUserId = userId.trim();
                    final String userCooldownKey = "OTP_COOLDOWN:USR:" + cleanUserId;
                    final String userResendKey = "OTP_RESENDS:USR:" + cleanUserId;

                    // 2. Inspect Sliding Window first so if all 3 slots are full, user immediately sees Max Resend message
                    return redis.opsForValue().get(userResendKey).defaultIfEmpty("")
                            .flatMap(preCheckRawState -> {
                                long preCheckNowMs = System.currentTimeMillis();
                                ResendWindowState preCheckState = parseAndPruneWindowState(preCheckRawState, preCheckNowMs, windowMs);
                                if (preCheckState.resends().size() >= maxResends) {
                                    log.warn("OTP Resend blocked for user={}: Sliding {}-min window full ({}/{} resends active).",
                                            LoginUtility.sanitizeLog(cleanUserId), resendWindowMin,
                                            preCheckState.resends().size(), maxResends);
                                    return Mono.error(new ResponseStatusException(
                                            HttpStatus.BAD_REQUEST,
                                            "Maximum resend limit reached. Kindly Wait."
                                    ));
                                }

                                // 3. Acquire 60-Second User Cooldown Lock (Also serializes concurrent requests for this user)
                                return redis.opsForValue().setIfAbsent(userCooldownKey, "locked", cooldownDuration)
                                        .flatMap(acquired -> {
                                            if (!Boolean.TRUE.equals(acquired)) {
                                                return redis.getExpire(userCooldownKey)
                                                        .flatMap(ttl -> {
                                                            long secondsLeft = Math.max(1, ttl.getSeconds());
                                                            return Mono.error(new ResponseStatusException(
                                                                    HttpStatus.BAD_REQUEST,
                                                                    "Please wait " + secondsLeft + " seconds before requesting another code."
                                                            ));
                                                        });
                                            }

                                            // 4. Re-verify & update Sliding 10-Minute Window atomically under the cooldown lock
                                            return redis.opsForValue().get(userResendKey).defaultIfEmpty("")
                                                    .flatMap(rawState -> {
                                                        long nowMs = System.currentTimeMillis();
                                                        ResendWindowState currentState = parseAndPruneWindowState(rawState, nowMs, windowMs);

                                                        if (currentState.resends().size() >= maxResends) {
                                                            return redis.delete(userCooldownKey)
                                                                    .then(Mono.error(new ResponseStatusException(
                                                                            HttpStatus.BAD_REQUEST,
                                                                            "Maximum resend limit reached. Kindly Wait."
                                                                    )));
                                                        }

                                                        List<Long> updatedResends = new ArrayList<>(currentState.resends());
                                                        updatedResends.add(nowMs);
                                                        long initAt = currentState.initAtMs() > 0 ? currentState.initAtMs() : nowMs;
                                                        ResendWindowState updatedState = new ResendWindowState(initAt, updatedResends);

                                                        int remainingResends = Math.max(0, maxResends - updatedResends.size());
                                                        String serializedState = serializeWindowState(updatedState);

                                                        log.info("Sliding Window OTP Resend for user={}: activeResendsInLast{}m={}, resendsRemaining={}",
                                                                LoginUtility.sanitizeLog(cleanUserId), resendWindowMin,
                                                                updatedResends.size(), remainingResends);

                                                        // 5. Save updated sliding window & new OTP state (resets failure count to 0 & refreshes 15m idle session)
                                                        return redis.opsForValue().set(userResendKey, serializedState, resendWindowDuration)
                                                                .then(saveOtpStateInternal(txId, cleanUserId, newPlainOtp, params))
                                                                .thenReturn(Tuples.of(newPlainOtp, cleanUserId, remainingResends));
                                                    });
                                        });
                            });
                });
    }

    /**
     * Verifies the OTP using constant-time cryptographic matching (BCrypt) on boundedElastic scheduler.
     * Refreshes the 15-minute sliding idle window on user activity.
     * Protected by an atomic lock to prevent double-click race conditions.
     */
    public Mono<String> verifyOtp(String txId, String inputOtp) {
        final LoginParam params = loginParamCacheService.getCachedLoginParam();
        final int maxFailures = params.getSafeOtpMaxAttempts();
        final Duration screenTimeout = Duration.ofMinutes(params.getSafeOtpScreenTimeoutMin());

        final String sessionKey = "OTP_SESSION:" + txId;
        final String txKey = "OTP_TX:" + txId;
        final String failKey = "OTP_FAILURES:" + txId;
        final String verifyLockKey = "OTP_VERIFY_LOCK:" + txId;

        // 0. Atomic Double-Click Protection Lock (10s TTL)
        return redis.opsForValue().setIfAbsent(verifyLockKey, "verifying", Duration.ofSeconds(10))
                .flatMap(lockAcquired -> {
                    if (!Boolean.TRUE.equals(lockAcquired)) {
                        return Mono.error(new ResponseStatusException(
                                HttpStatus.BAD_REQUEST,
                                "Verification already in progress. Please wait."
                        ));
                    }

                    // 1. Check if the 15-minute OTP entry screen session is still active
                    return redis.opsForValue().get(sessionKey)
                            .switchIfEmpty(
                                    redis.delete(verifyLockKey).then(Mono.error(new ResponseStatusException(
                                            HttpStatus.UNAUTHORIZED,
                                            "Your session has timed out. Please log in again."
                                    )))
                            )
                            .flatMap(sessionUserId -> {
                                final String cleanUserId = sessionUserId.trim();
                                // Refresh the 15-minute sliding idle timeout since the user is actively interacting
                                return Mono.when(
                                                redis.expire(sessionKey, screenTimeout),
                                                redis.expire("OTP_ACTIVE_TX:USR:" + cleanUserId, screenTimeout)
                                        )
                                        .then(redis.opsForValue().get(txKey))
                                        .switchIfEmpty(
                                                redis.delete(verifyLockKey).then(Mono.error(new ResponseStatusException(
                                                        HttpStatus.BAD_REQUEST,
                                                        "The code is invalid or has expired. Please request a new code."
                                                )))
                                        )
                                        .flatMap(payload ->
                                                Mono.fromCallable(() -> {
                                                            Map<String, String> data = mapper.readValue(payload, new TypeReference<>() {
                                                            });
                                                            String userId = data.get("userId");
                                                            String storedHash = data.get("otpHash");
                                                            boolean matched = passwordEncoder.matches(inputOtp, storedHash);
                                                            return Tuples.of(userId, matched);
                                                        })
                                                        .subscribeOn(Schedulers.boundedElastic())
                                                        .flatMap(result -> {
                                                            String userId = result.getT1().trim();
                                                            boolean matched = result.getT2();

                                                            if (matched) {
                                                                // SUCCESS (Section 2.2.8): Delete all OTP & User quota keys
                                                                return cleanupAllOtpKeysOnSuccess(txId, userId).thenReturn(userId);
                                                            } else {
                                                                // FAILURE (Section 2.2.6): Atomic increment wrong attempts
                                                                return redis.opsForValue().increment(failKey)
                                                                        .flatMap(failCount -> {
                                                                            if (failCount >= maxFailures) {
                                                                                return Mono.when(
                                                                                                redis.delete(txKey),
                                                                                                redis.delete(failKey),
                                                                                                redis.delete(verifyLockKey)
                                                                                        )
                                                                                        .then(Mono.error(new ResponseStatusException(
                                                                                                HttpStatus.BAD_REQUEST,
                                                                                                "Too many incorrect attempts. The code has been expired. Please request a new code."
                                                                                        )));
                                                                            }
                                                                            long remaining = maxFailures - failCount;
                                                                            return redis.delete(verifyLockKey)
                                                                                    .then(Mono.error(new ResponseStatusException(
                                                                                            HttpStatus.BAD_REQUEST,
                                                                                            "Invalid code. " + remaining + " attempts remaining."
                                                                                    )));
                                                                        });
                                                            }
                                                        })
                                        );
                            })
                            .onErrorResume(e -> {
                                if (e instanceof ResponseStatusException) {
                                    return Mono.error(e);
                                }
                                log.error("Unexpected error during OTP verification for txId={}", LoginUtility.sanitizeLog(txId), e);
                                return redis.delete(verifyLockKey)
                                        .then(Mono.error(new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR,
                                                "Redis payload corruption")));
                            });
                });
    }

    /**
     * Internal helper: Hashes the OTP on boundedElastic and saves the transaction state in Redis.
     */
    private Mono<Void> saveOtpStateInternal(String txId, String userId, String plainOtp, LoginParam params) {
        final Duration otpValidity = Duration.ofMinutes(params.getSafeOtpValidityMin());
        final Duration screenTimeout = Duration.ofMinutes(params.getSafeOtpScreenTimeoutMin());

        return Mono.fromCallable(() -> {
                    String hash = passwordEncoder.encode(plainOtp);
                    return mapper.writeValueAsString(Map.of("userId", userId, "otpHash", hash));
                })
                .subscribeOn(Schedulers.boundedElastic())
                .flatMap(payload -> {
                    List<Mono<?>> operations = new ArrayList<>();

                    // 1. Register this txId as the ONLY active OTP session for this user
                    operations.add(redis.opsForValue().set("OTP_ACTIVE_TX:USR:" + userId, txId, screenTimeout));

                    // 2. Overall 15-Minute OTP Screen Session Tracker
                    operations.add(redis.opsForValue().set("OTP_SESSION:" + txId, userId, screenTimeout));

                    // 3. Active 5-Minute OTP Code Hash
                    operations.add(redis.opsForValue().set("OTP_TX:" + txId, payload, otpValidity));

                    // 4. Reset wrong attempt counter to 0 for the new code
                    operations.add(redis.opsForValue().set("OTP_FAILURES:" + txId, "0", otpValidity));

                    return Mono.when(operations)
                            .doOnSuccess(v -> log.info("Saved OTP State txId={} for user={}",
                                    LoginUtility.sanitizeLog(txId), LoginUtility.sanitizeLog(userId)));
                });
    }

    /**
     * Deletes all Redis keys (both txId keys and User quota keys) upon successful verification.
     */
    private Mono<Void> cleanupAllOtpKeysOnSuccess(String txId, String userId) {
        return Mono.when(
                redis.delete("OTP_SESSION:" + txId),
                redis.delete("OTP_TX:" + txId),
                redis.delete("OTP_FAILURES:" + txId),
                redis.delete("OTP_VERIFY_LOCK:" + txId),
                redis.delete("OTP_ACTIVE_TX:USR:" + userId),
                redis.delete("OTP_COOLDOWN:USR:" + userId),
                redis.delete("OTP_RESENDS:USR:" + userId)
        );
    }

    /**
     * Compensating transaction for Initial Login: Cleans up the Redis state if Kafka fails during /login.
     * Removes only the latest sliding-window entry added by this failed attempt.
     */
    public Mono<Void> rollbackInitialOtpState(String txId, String userId) {
        final String cleanUserId = userId != null ? userId.trim() : "";
        return Mono.when(
                redis.delete("OTP_SESSION:" + txId),
                redis.delete("OTP_TX:" + txId),
                redis.delete("OTP_FAILURES:" + txId),
                redis.delete("OTP_ACTIVE_TX:USR:" + cleanUserId),
                redis.delete("OTP_COOLDOWN:USR:" + cleanUserId),
                rollbackSlidingWindowEntry(cleanUserId, true)
        ).doOnSuccess(v -> log.info("Rolled back initial OTP state for txId={}", LoginUtility.sanitizeLog(txId)));
    }

    /**
     * Compensating transaction for Resend: If Kafka fails during /resend-otp,
     * preserves OTP_SESSION, removes the latest resend timestamp from the sliding window,
     * and releases the 60s cooldown lock so the user can retry.
     */
    public Mono<Void> rollbackResendState(String txId, String userId) {
        final String cleanUserId = userId != null ? userId.trim() : "";
        return Mono.when(
                redis.delete("OTP_COOLDOWN:USR:" + cleanUserId),
                rollbackSlidingWindowEntry(cleanUserId, false)
        ).doOnSuccess(v -> log.info("Rolled back resend sliding window entry and cooldown for txId={}", LoginUtility.sanitizeLog(txId)));
    }

    // =========================================================================================
    //                        SLIDING WINDOW SERIALIZATION & PRUNING HELPERS
    // =========================================================================================

    /**
     * Parses the user's sliding window state from Redis and prunes any resend timestamps
     * older than (nowMs - windowMs). Gracefully handles empty or legacy integer values.
     */
    private ResendWindowState parseAndPruneWindowState(String rawJson, long nowMs, long windowMs) {
        if (rawJson == null || rawJson.isBlank()) {
            return new ResendWindowState(0L, List.of());
        }

        final long cutoffMs = nowMs - windowMs;
        final String trimmed = rawJson.trim();

        try {
            // Backward compatibility: If a pre-deployment integer string ("0", "1", etc.) exists in Redis
            if (!trimmed.startsWith("{")) {
                int legacyCount = Integer.parseInt(trimmed);
                List<Long> migrated = new ArrayList<>(Math.max(0, legacyCount));
                for (int i = 0; i < legacyCount; i++) {
                    migrated.add(nowMs);
                }
                return new ResendWindowState(nowMs, migrated);
            }

            ResendWindowState parsed = mapper.readValue(trimmed, ResendWindowState.class);
            List<Long> validResends = new ArrayList<>();
            if (parsed.resends() != null) {
                for (Long ts : parsed.resends()) {
                    if (ts != null && ts > cutoffMs) {
                        validResends.add(ts);
                    }
                }
            }

            boolean isInitRecent = parsed.initAtMs() > cutoffMs;
            if (!isInitRecent && validResends.isEmpty()) {
                return new ResendWindowState(0L, List.of());
            }

            long effectiveInitAt = isInitRecent
                    ? parsed.initAtMs()
                    : validResends.get(0);

            return new ResendWindowState(effectiveInitAt, validResends);
        } catch (Exception e) {
            log.warn("Failed to parse OTP sliding window state '{}'. Resetting window.", LoginUtility.sanitizeLog(trimmed));
            return new ResendWindowState(0L, List.of());
        }
    }

    /**
     * Serializes the sliding window state to JSON for Redis storage.
     */
    private String serializeWindowState(ResendWindowState state) {
        try {
            return mapper.writeValueAsString(state);
        } catch (Exception e) {
            log.error("Failed to serialize ResendWindowState", e);
            return "{\"initAtMs\":" + state.initAtMs() + ",\"resends\":[]}";
        }
    }

    /**
     * Removes the most recent timestamp from the user's sliding window if Kafka dispatch fails.
     */
    private Mono<Void> rollbackSlidingWindowEntry(String cleanUserId, boolean deleteIfInitialOnly) {
        if (cleanUserId.isEmpty()) {
            return Mono.empty();
        }
        final String userResendKey = "OTP_RESENDS:USR:" + cleanUserId;
        final LoginParam params = loginParamCacheService.getCachedLoginParam();
        final Duration resendWindowDuration = Duration.ofMinutes(params.getSafeOtpResendWindowMin());
        final long windowMs = resendWindowDuration.toMillis();

        return redis.opsForValue().get(userResendKey).defaultIfEmpty("")
                .flatMap(raw -> {
                    if (raw.isEmpty()) {
                        return Mono.empty();
                    }
                    long nowMs = System.currentTimeMillis();
                    ResendWindowState state = parseAndPruneWindowState(raw, nowMs, windowMs);
                    List<Long> currentResends = new ArrayList<>(state.resends());

                    if (!currentResends.isEmpty()) {
                        // Pop the most recent resend timestamp that failed to dispatch
                        currentResends.remove(currentResends.size() - 1);
                        ResendWindowState rolledBack = new ResendWindowState(state.initAtMs(), currentResends);
                        return redis.opsForValue().set(userResendKey, serializeWindowState(rolledBack), resendWindowDuration).then();
                    } else if (deleteIfInitialOnly) {
                        // Initial login failed before any resends were made: delete the window key completely
                        return redis.delete(userResendKey).then();
                    }
                    return Mono.empty();
                });
    }

    /**
     * Internal representation of the rolling 10-minute OTP resend window in Redis.
     */
    private record ResendWindowState(long initAtMs, List<Long> resends) {
    }

    /**
     * Value object returned when initiating a user's OTP session on /login.
     */
    public record OtpSessionInitResult(
            int expiresInSeconds,
            int resendCooldownSeconds,
            int resendsRemaining,
            int otpScreenTimeoutMin
    ) {
    }
}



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
        log.info("Fetching role-wise data for userId: {}", LoginUtility.sanitizeLog(cleanUserId));
        try {
            return loginParamCacheService.getCachedMenuResponse(cleanUserId, key -> {
                List<PermissionRow> rows = rolePermissionsRepository.findAllPermissionsByUserId(key);

                if (rows == null || rows.isEmpty()) {
                    log.info("No permissions found for userId: {}", LoginUtility.sanitizeLog(key));
                    return new MenuResponse(Collections.emptyList());
                }
                return menuService.transformFromProjection(rows);
            });
        } catch (Exception e) {
            log.error("Error fetching permissions for userId: {}", LoginUtility.sanitizeLog(cleanUserId), e);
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
        final String encryptedPassword = userCredentials.getPassword();

        UserDto result = new UserDto();
        result.setUserId(userId);

        // Anti-Enumeration Generic Message
        String genericAuthError = "Invalid User ID or Password.";

        // 1. LOCAL DB EXISTENCE CHECK
        User user = userRepository.findByUserId(userId);
        if (user == null) {
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage(genericAuthError);
            log.warn("Login blocked: User {} not found in local DB.", LoginUtility.sanitizeLog(userId));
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
        result.setPasswordLoginStatus(user.getPasswordLogin());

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
            log.warn("Login rejected for user {}: Empty password payload.", LoginUtility.sanitizeLog(userId));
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
            log.error("Login rejected for user {}: Payload decryption failed", LoginUtility.sanitizeLog(userId));
            result.setValidCredentials(false);
            result.setAccountLocked(false);
            result.setMessage("Security Error: Invalid encrypted payload.");
            attempt.setFailureReason("Payload Decryption Failed");
            loginAttemptRepository.save(attempt);
            return result;
        }

        if (rawPassword == null || rawPassword.isBlank()) {
            log.warn("Login rejected for user {}: Decrypted password is blank.", LoginUtility.sanitizeLog(userId));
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
            log.info("Processing LDAP Login for user: {}", LoginUtility.sanitizeLog(userId));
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
                log.warn("LDAP Security Exception for {}: {}", LoginUtility.sanitizeLog(userId), se.getMessage());
                attempt.setFailureReason(se.getMessage());
                result.setValidCredentials(false);
                result.setAccountLocked(se.getMessage().toLowerCase().contains("locked"));
                result.setMessage(se.getMessage());
            } catch (RuntimeException e) {
                log.error("LDAP Server Error for user {}: {}", LoginUtility.sanitizeLog(userId), e.getMessage());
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
        log.info("Password-based login for userId={}", LoginUtility.sanitizeLog(user.getUserId()));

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
            out.setPasswordLoginStatus(user.getPasswordLogin());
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
        String userId = sanitizeAndValidateUserId(userCredentials.getUserId());
        String encryptedPassword = userCredentials.getPassword();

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
                log.error("Update password rejected for user {}: Payload decryption failed", LoginUtility.sanitizeLog(userId));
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
            log.warn("Data integrity violation while updating password for userId={}", LoginUtility.sanitizeLog(userId), e);
            userCredentials.setMessage("Failed to change password, please try again");
        } catch (ObjectOptimisticLockingFailureException e) {
            log.warn("Optimistic locking failure while updating password for userId={}", LoginUtility.sanitizeLog(userId), e);
            userCredentials.setMessage("The user data was modified by another process, please retry");
        } catch (JpaSystemException e) {
            log.error("JPA system error while updating password for userId={}", LoginUtility.sanitizeLog(userId), e);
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

        // 1. STRICT CONTACT VALIDATION & FAIL-FAST BARRIER (M1 Indian Mobile + @sbi.co.in Email)
        ValidatedContacts contacts = resolveValidatedContacts(tokenData, userDto.getUserId());

        if (!contacts.hasMobile() && !contacts.hasEmail()) {
            log.error("Login halted for user {}: No valid registered mobile or @sbi.co.in email found.",
                    LoginUtility.sanitizeLog(userDto.getUserId()));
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
        userDto.setUserStatus(user.getPasswordLogin());
        userDto.setPasswordLoginStatus(user.getPasswordLogin());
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
                                            LoginUtility.sanitizeLog(userId));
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
        userDto.setUserStatus(user.getPasswordLogin());
        userDto.setPasswordLoginStatus(user.getPasswordLogin());
        userDto.setUser(initializeTokenData(user, userRole));
        return userDto;
    }

    /**
     * Fortify Taint Validation Barrier for Database Primary/Foreign Key lookups.
     */
    private String sanitizeAndValidateUserId(String rawUserId) {
        if (rawUserId == null) {
            return "";
        }
        String clean = rawUserId.trim().toLowerCase();
        if (!SAFE_USER_ID_PATTERN.matcher(clean).matches()) {
            log.warn("Rejected malformed userId input: {}", LoginUtility.sanitizeLog(rawUserId));
            return "";
        }
        return clean;
    }

    private String determineMethodString(char mode) {
        if (mode == Constants.LDAP) return "LDAP";
        if (mode == Constants.PWD_MODE) return Constants.PASSWORD_BASED_LOGIN;
        return Constants.SSO_BASED_LOGIN;
    }

    private void handleAccountLocked(LoginAttempt attempt, UserDto result, User user) {
        result.setValidCredentials(false);
        result.setPasswordLoginStatus(user.getPasswordLogin());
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

        log.info("Credentials validated for userId={}", LoginUtility.sanitizeLog(user.getUserId()));

        UserTokenDataDto tokenData = initializeTokenData(user, userRole);
        result.setUser(tokenData);
    }


    private void handleFailure(LoginAttempt attempt, UserDto userInfo, User user, LoginParam loginParam, String reason) {
        log.warn("Login failed for user {}: {}", LoginUtility.sanitizeLog(user.getUserId()), LoginUtility.sanitizeLog(reason));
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

        // Log operational warnings when DB contains non-empty but malformed/unauthorized contact data (no PII logged)
        if (!rawMobile.isEmpty() && !hasMobile) {
            log.warn("Invalid mobile number in DB ignored for user={}: length={}",
                    LoginUtility.sanitizeLog(userId), rawMobile.length());
        }
        if (!rawEmail.isEmpty() && !hasEmail) {
            log.warn("Invalid or non-SBI email in DB ignored for user={}",
                    LoginUtility.sanitizeLog(userId));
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

