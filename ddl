SQL Injection (12 issues)
Abstract
Constructing a dynamic SQL statement with input from an untrusted source might allow an attacker to modify the
statement's meaning or execute arbitrary SQL commands.
Explanation
SQL injection errors occur when: 1. Data enters a program from an untrusted source. 2. The data is used to
dynamically construct a SQL query. Example 1: The following code dynamically constructs and executes a SQL
query that searches for items matching a specified name. The query restricts the items displayed to those where the
owner matches the user name of the currently-authenticated user.
...
 String userName = ctx.getAuthenticatedUserName();
 String itemName = request.getParameter("itemName");
 String query = "SELECT * FROM items WHERE owner = '"
 + userName + "' AND itemname = '"
 + itemName + "'";
 ResultSet rs = stmt.execute(query);
...
The query intends to execute the following code:
 SELECT * FROM items
 WHERE owner = <userName>
 AND itemname = <itemName>;
However, because the query is constructed dynamically by concatenating a constant base query string and a user input
string, the query only behaves correctly if itemName does not contain a single-quote character. If an attacker with
the user name wiley enters the string "name' OR 'a'='a" for itemName, then the query becomes the
following:
 SELECT * FROM items
 WHERE owner = 'wiley'
 AND itemname = 'name' OR 'a'='a';
The addition of the OR 'a'='a' condition causes the where clause to always evaluate to true, so the query becomes
logically equivalent to the much simpler query:
 SELECT * FROM items;
This simplification of the query allows the attacker to bypass the requirement that the query must only return items
owned by the authenticated user. The query now returns all entries stored in the items table, regardless of their
specified owner. Example 2: This example examines the effects of a different malicious value passed to the query
constructed and executed in Example 1. If an attacker with the user name wiley enters the string "name';
DELETE FROM items; --" for itemName, then the query becomes the following two queries:
 SELECT * FROM items
 WHERE owner = 'wiley'
 AND itemname = 'name';
 DELETE FROM items;
 --'
Many database servers, including Microsoft(R) SQL Server 2000, allow multiple SQL statements separated by
semicolons to be executed at once. While this attack string results in an error on Oracle and other database servers that
do not allow the batch-execution of statements separated by semicolons, on databases that do allow batch execution,
this type of attack allows the attacker to execute arbitrary commands against the database. Notice the trailing pair of
hyphens (--), which specifies to most database servers that the remainder of the statement is to be treated as a
comment and not executed [4]. In this case the comment character serves to remove the trailing single-quote left over
from the modified query. On a database where comments are not allowed to be used in this way, the general attack
could still be made effective using a trick similar to the one shown in Example 1. If an attacker enters the string "
String query = "SELECT * FROM items WHERE itemname=? AND owner=?";
 PreparedStatement stmt = conn.prepareStatement(query);
 stmt.setString(1, itemName);
 stmt.setString(2, userName);
 ResultSet results = stmt.execute();
...
And here is an Android equivalent:
...
 PasswordAuthentication pa = authenticator.getPasswordAuthentication();
 String userName = pa.getUserName();
 String itemName = this.getIntent().getExtras().getString("itemName");
 String query = "SELECT * FROM items WHERE itemname=? AND owner=?";
 SQLiteDatabase db = this.openOrCreateDatabase("DB", MODE_PRIVATE, null);
 Cursor c = db.rawQuery(query, new Object[]{itemName, userName});
...
More complicated scenarios, often found in report generation code, require that user input affect the structure of the
SQL statement, for instance by adding a dynamic constraint in the WHERE clause. Do not use this requirement to
justify concatenating user input to create a query string. Prevent SQL injection attacks where user input must affect
command structure with a level of indirection: create a set of legitimate strings that correspond to different elements
you might include in a SQL statement. When constructing a statement, use input from the user to select from this set
of application-controlled values.
Issue Summary
Engine Breakdown
SCA WebInspect SecurityScope Total
SQL Injection 12 0 0 12
Total 12 0 0 12
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 909 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 909 (SQL Injection) Critical
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:81
URL: null
78 @PostMapping("/export-data")
79 public ResponseEntity<Resource> exportData(
80 @RequestHeader("Authorization") String token,
81 @Valid @RequestBody AdminSupportDTO dto,
82 HttpServletRequest request) {
83
84 String userId = extractUserId(token);
Sink Details
Sink: java.sql.Connection.prepareStatement()
Enclosing Method: createPreparedStatement()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:909
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
906
907 jdbcTemplate.query(
908 connection -> {
909 PreparedStatement ps = connection.prepareStatement(safeSql);
910 ps.setFetchSize(FETCH_SIZE);
911 return ps;
912 },
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 942 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:81
URL: null
78 @PostMapping("/export-data")
79 public ResponseEntity<Resource> exportData(
80 @RequestHeader("Authorization") String token,
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 942 (SQL Injection) Critical
81 @Valid @RequestBody AdminSupportDTO dto,
82 HttpServletRequest request) {
83
84 String userId = extractUserId(token);
Sink Details
Sink: java.sql.Connection.prepareStatement()
Enclosing Method: createPreparedStatement()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:942
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
939
940 jdbcTemplate.query(
941 connection -> {
942 PreparedStatement ps = connection.prepareStatement(safeSql);
943 ps.setFetchSize(FETCH_SIZE);
944 return ps;
945 },
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 1031 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:81
URL: null
78 @PostMapping("/export-data")
79 public ResponseEntity<Resource> exportData(
80 @RequestHeader("Authorization") String token,
81 @Valid @RequestBody AdminSupportDTO dto,
82 HttpServletRequest request) {
83
84 String userId = extractUserId(token);
Sink Details
Sink: java.sql.Connection.prepareStatement()
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 1031 (SQL Injection) Critical
Enclosing Method: createPreparedStatement()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:1031
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
1028
1029 jdbcTemplate.query(
1030 connection -> {
1031 PreparedStatement ps = connection.prepareStatement(safeSql);
1032 ps.setFetchSize(FETCH_SIZE);
1033 return ps;
1034 },
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 461 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: executeAdminSql(1)
From: com.fincore.transactions_service.controller.AdminSupportController.executeAdm
inSql
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:49
URL: null
46 @PostMapping("/admin-execute")
47 public ResponseEntity<?> executeAdminSql(
48 @RequestHeader("Authorization") String token,
49 @Valid @RequestBody AdminSupportDTO dto,
50 HttpServletRequest request) {
51
52 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.queryForObject()
Enclosing Method: executeAdminSql()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:461
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
458 log.info("Executing SINGLE SELECT statement. Pagination applied (Page: {}, Size: {})", page, size);
459
460 String countSql = "SELECT COUNT(*) FROM (\n" + executableSelect + "\n) CNT";
461 Integer total = jdbcTemplate.queryForObject(countSql, Integer.class);
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 461 (SQL Injection) Critical
462 if (total == null) {
463 total = 0;
464 }
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 525 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: executeAdminSql(1)
From: com.fincore.transactions_service.controller.AdminSupportController.executeAdm
inSql
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:49
URL: null
46 @PostMapping("/admin-execute")
47 public ResponseEntity<?> executeAdminSql(
48 @RequestHeader("Authorization") String token,
49 @Valid @RequestBody AdminSupportDTO dto,
50 HttpServletRequest request) {
51
52 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.execute()
Enclosing Method: executeAdminSql()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:525
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
522 log.info("Executing Statement {}/{} (length={})", (i + 1), cleanStatements.size(), sql.length());
523
524 try {
525 jdbcTemplate.execute(sql);
526 successCount++;
527
528 String upperSql = stripLiteralsAndComments(sql).trim().toUpperCase(Locale.ROOT);
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 1001 (SQL Injection) Critical
Issue Details
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 1001 (SQL Injection) Critical
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:81
URL: null
78 @PostMapping("/export-data")
79 public ResponseEntity<Resource> exportData(
80 @RequestHeader("Authorization") String token,
81 @Valid @RequestBody AdminSupportDTO dto,
82 HttpServletRequest request) {
83
84 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.query()
Enclosing Method: exportJson()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:1001
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
998 String safeSql = sanitizeReadOnlySql(sql);
999
1000 try {
1001 List<AdminSupportExecutor.RowData> rows = jdbcTemplate.query(safeSql, (rs, rowNum) -> {
1002 ResultSetMetaData meta = rs.getMetaData();
1003 int cols = meta.getColumnCount();
1004 AdminSupportExecutor.RowData map = new AdminSupportExecutor.RowData();
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 473 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: executeAdminSql(1)
From: com.fincore.transactions_service.controller.AdminSupportController.executeAdm
inSql
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 473 (SQL Injection) Critical
ler.java:49
URL: null
46 @PostMapping("/admin-execute")
47 public ResponseEntity<?> executeAdminSql(
48 @RequestHeader("Authorization") String token,
49 @Valid @RequestBody AdminSupportDTO dto,
50 HttpServletRequest request) {
51
52 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.query()
Enclosing Method: executeAdminSql()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:473
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
470 List<Object> columns = new ArrayList<>();
471 List<AdminSupportExecutor.RowData> rawRows = new ArrayList<>();
472
473 jdbcTemplate.query(paginatedSql, (ResultSetExtractor<Void>) rs -> {
474 ResultSetMetaData metaData = rs.getMetaData();
475 int columnCount = metaData.getColumnCount();
476
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 830 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:81
URL: null
78 @PostMapping("/export-data")
79 public ResponseEntity<Resource> exportData(
80 @RequestHeader("Authorization") String token,
81 @Valid @RequestBody AdminSupportDTO dto,
82 HttpServletRequest request) {
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 830 (SQL Injection) Critical
83
84 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.queryForObject()
Enclosing Method: validateExportLimit()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:830
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
827 private long validateExportLimit(String sql) {
828 String safeSql = sanitizeReadOnlySql(sql);
829 String countSql = "SELECT COUNT(*) FROM (\n" + safeSql + "\n) CNT";
830 Long count = jdbcTemplate.queryForObject(countSql, Long.class);
831
832 if (count == null) {
833 count = 0L;
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
382 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.FileInputStream.FileInputStream()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:310
307 try (Connection connection = dataSource.getConnection();
308 Statement statement = connection.createStatement();
309 BufferedReader reader = new BufferedReader(
310 new InputStreamReader(new FileInputStream(sqlFile), StandardCharsets.UTF_8))) {
311
312 connection.setAutoCommit(false);
313 try {
Sink Details
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
382 (SQL Injection) High
Sink: java.sql.Statement.execute()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:382
Taint Flags: FILE_SYSTEM, NO_NEW_LINE, START_CHECKED_STRING
379 deleteCount, otherCount, lineNumber, "Flushed batch before DDL"
380 );
381 }
382 statement.execute(sql);
383 connection.commit();
384 executedCount++;
385 } else {
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
382 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.BufferedReader.readLine()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:322
319 int lineNumber = 0;
320 int batchCounter = 0;
321
322 while ((line = reader.readLine()) != null) {
323 lineNumber++;
324 bytesRead += line.length() + 1L;
325
Sink Details
Sink: java.sql.Statement.execute()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:382
Taint Flags: NO_NEW_LINE, START_CHECKED_STRING, STREAM
379 deleteCount, otherCount, lineNumber, "Flushed batch before DDL"
380 );
381 }
382 statement.execute(sql);
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
382 (SQL Injection) High
383 connection.commit();
384 executedCount++;
385 } else {
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
386 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.BufferedReader.readLine()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:322
319 int lineNumber = 0;
320 int batchCounter = 0;
321
322 while ((line = reader.readLine()) != null) {
323 lineNumber++;
324 bytesRead += line.length() + 1L;
325
Sink Details
Sink: java.sql.Statement.addBatch()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:386
Taint Flags: NO_NEW_LINE, START_CHECKED_STRING, STREAM
383 connection.commit();
384 executedCount++;
385 } else {
386 statement.addBatch(sql);
387 batchCounter++;
388
389 if (batchCounter >= COMMIT_BATCH_SIZE) {
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
386 (SQL Injection) High
Issue Details
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
386 (SQL Injection) High
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.FileInputStream.FileInputStream()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:310
307 try (Connection connection = dataSource.getConnection();
308 Statement statement = connection.createStatement();
309 BufferedReader reader = new BufferedReader(
310 new InputStreamReader(new FileInputStream(sqlFile), StandardCharsets.UTF_8))) {
311
312 connection.setAutoCommit(false);
313 try {
Sink Details
Sink: java.sql.Statement.addBatch()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:386
Taint Flags: FILE_SYSTEM, NO_NEW_LINE, START_CHECKED_STRING
383 connection.commit();
384 executedCount++;
385 } else {
386 statement.addBatch(sql);
387 batchCounter++;
388
389 if (batchCounter >= COMMIT_BATCH_SIZE) {
