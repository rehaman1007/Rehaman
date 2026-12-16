Privacy Violation (4 issues)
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
Privacy Violation 4 0 0 4
Total 4 0 0 4
Privacy Violation Critical
Package: .com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 577 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read resolvedPasswordLoginStatus
From: com.fincore.gateway.Service.LoginServiceImpl.recordMfaLoginSuccessAndGetProfi
le
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:629
626 UserDto userDto = new UserDto();
627 userDto.setUserId(user.getUserId());
628 userDto.setLastLoginAt(now);
629 userDto.setUserStatus(resolvedPasswordLoginStatus);
630 userDto.setPasswordLoginStatus(resolvedPasswordLoginStatus);
631 userDto.setValidCredentials(true);
632 userDto.setUser(initializeTokenData(user, userRole));
Privacy Violation Critical
Package: .com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 577 (Privacy
Violation) Critical
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: apply()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:577
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
574 return Mono.fromCallable(this::generateNewAesKey)
575 .flatMap(aesKey -> {
576 log.info("Attempting to write AES key to Redis for user: '{}', TTL: {} seconds",
577 maskedUserId, refreshTokenTtl);
578
579 return redisTemplate.opsForValue()
580 .set(redisKey, aesKey, Duration.ofSeconds(refreshTokenTtl))
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 577 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read resolvedPasswordLoginStatus
From: com.fincore.gateway.Service.LoginServiceImpl.recordMfaLoginSuccessAndGetProfi
le
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:630
627 userDto.setUserId(user.getUserId());
628 userDto.setLastLoginAt(now);
629 userDto.setUserStatus(resolvedPasswordLoginStatus);
630 userDto.setPasswordLoginStatus(resolvedPasswordLoginStatus);
631 userDto.setValidCredentials(true);
632 userDto.setUser(initializeTokenData(user, userRole));
633 return userDto;
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: apply()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:577
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
574 return Mono.fromCallable(this::generateNewAesKey)
575 .flatMap(aesKey -> {
576 log.info("Attempting to write AES key to Redis for user: '{}', TTL: {} seconds",
577 maskedUserId, refreshTokenTtl);
Privacy Violation Critical
Package: .com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 577 (Privacy
Violation) Critical
578
579 return redisTemplate.opsForValue()
580 .set(redisKey, aesKey, Duration.ofSeconds(refreshTokenTtl))
Package: com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 453 (Privacy
Violation) Critical
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read resolvedPasswordLoginStatus
From: com.fincore.gateway.Service.LoginServiceImpl.recordMfaLoginSuccessAndGetProfi
le
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:629
626 UserDto userDto = new UserDto();
627 userDto.setUserId(user.getUserId());
628 userDto.setLastLoginAt(now);
629 userDto.setUserStatus(resolvedPasswordLoginStatus);
630 userDto.setPasswordLoginStatus(resolvedPasswordLoginStatus);
631 userDto.setValidCredentials(true);
632 userDto.setUser(initializeTokenData(user, userRole));
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: generateSessionAndTokens()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:453
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
450 * Generate Session and Tokens after successful logic pass for both /login and /verify-otp
451 */
452 private Mono<ResponseEntity<ApiResponse<?>>> generateSessionAndTokens(UserDto user, ServerHttpResponse response) {
453 log.info("Generating JWE Tokens for user {}.", maskUserIdForLog(user.getUserId()));
454
455 // JWE CHANGE: Because JWE needs the encryption key first, we generate/fetch it before token creation.
456 return generateAndStoreAesKey(user.getUserId())
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 453 (Privacy
Violation) Critical
Issue Details
Privacy Violation Critical
Package: com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 453 (Privacy
Violation) Critical
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read resolvedPasswordLoginStatus
From: com.fincore.gateway.Service.LoginServiceImpl.recordMfaLoginSuccessAndGetProfi
le
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:630
627 userDto.setUserId(user.getUserId());
628 userDto.setLastLoginAt(now);
629 userDto.setUserStatus(resolvedPasswordLoginStatus);
630 userDto.setPasswordLoginStatus(resolvedPasswordLoginStatus);
631 userDto.setValidCredentials(true);
632 userDto.setUser(initializeTokenData(user, userRole));
633 return userDto;
Sink Details
Sink: org.slf4j.Logger.info()
Enclosing Method: generateSessionAndTokens()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:453
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
450 * Generate Session and Tokens after successful logic pass for both /login and /verify-otp
451 */
452 private Mono<ResponseEntity<ApiResponse<?>>> generateSessionAndTokens(UserDto user, ServerHttpResponse response) {
453 log.info("Generating JWE Tokens for user {}.", maskUserIdForLog(user.getUserId()));
454
455 // JWE CHANGE: Because JWE needs the encryption key first, we generate/fetch it before token creation.
456 return generateAndStoreAesKey(user.getUserId())


Also Access Control: Database (3 issues) are not resolved
