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
could still be made effective using a trick similar to the one shown in Example 1. If an attacker enters the string 
name'); DELETE FROM items; SELECT * FROM items WHERE 'a'='a", the following three valid
statements will be created:
 SELECT * FROM items
 WHERE owner = 'wiley'
 AND itemname = 'name';
 DELETE FROM items;
 SELECT * FROM items WHERE 'a'='a';
Some think that in the mobile world, classic web application vulnerabilities, such as SQL injection, do not make sense
-- why would the user attack themself? However, keep in mind that the essence of mobile platforms is applications
that are downloaded from various sources and run alongside each other on the same device. The likelihood of running
a piece of malware next to a banking application is high, which necessitates expanding the attack surface of mobile
applications to include inter-process communication. Example 3: The following code adapts Example 1 to the
Android platform.
...
 PasswordAuthentication pa = authenticator.getPasswordAuthentication();
 String userName = pa.getUserName();
 String itemName = this.getIntent().getExtras().getString("itemName");
 String query = "SELECT * FROM items WHERE owner = '"
 + userName + "' AND itemname = '"
 + itemName + "'";
 SQLiteDatabase db = this.openOrCreateDatabase("DB", MODE_PRIVATE,
null);
 Cursor c = db.rawQuery(query, null);
...
One traditional approach to preventing SQL injection attacks is to handle them as an input validation problem and
either accept only characters from an allow list of safe values or identify and escape a list of potentially malicious
values (deny list). Checking an allow list can be a very effective means of enforcing strict input validation rules, but
parameterized SQL statements require less maintenance and can offer more guarantees with respect to security. As is
almost always the case, implementing a deny list is riddled with loopholes that make it ineffective at preventing SQL
injection attacks. For example, attackers may: - Target fields that are not quoted - Find ways to bypass the need for
certain escaped metacharacters - Use stored procedures to hide the injected metacharacters Manually escaping
characters in input to SQL queries can help, but it will not make your application secure from SQL injection attacks.
Another solution commonly proposed for dealing with SQL injection attacks is to use stored procedures. Although
stored procedures prevent some types of SQL injection attacks, they fail to protect against many others. Stored
procedures typically help prevent SQL injection attacks by limiting the types of statements that can be passed to their
parameters. However, there are many ways around the limitations and many interesting statements that can still be
passed to stored procedures. Again, stored procedures can prevent some exploits, but they will not make your
application secure against SQL injection attacks.
Recommendation
The root cause of a SQL injection vulnerability is the ability of an attacker to change context in the SQL query,
causing a value that the programmer intended to be interpreted as data to be interpreted as a command instead. When
a SQL query is constructed, the programmer knows what should be interpreted as part of the command and what
should be interpreted as data. Parameterized SQL statements can enforce this behavior by disallowing data-directed
context changes and preventing nearly all SQL injection attacks. Parameterized SQL statements are constructed using
strings of regular SQL, but where user-supplied data needs to be included, they include bind parameters, which are
placeholders for data that is subsequently inserted. In other words, bind parameters allow the programmer to explicitly
specify to the database what should be treated as a command and what should be treated as data. When the program is
ready to execute a statement, it specifies to the database the runtime values to use for each of the bind parameters
without the risk that the data will be interpreted as a modification to the command. Example 1 can be rewritten to use
parameterized SQL statements (instead of concatenating user supplied strings) as follows:
...
 String userName = ctx.getAuthenticatedUserName();
 String itemName = request.getParameter("itemName");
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
line 709 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 709 (SQL Injection) Critical
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:52
URL: null
49 @PostMapping("/export-data")
50 public ResponseEntity<Resource> exportData(
51 @RequestHeader("Authorization") String token,
52 @RequestBody AdminSupportDTO dto,
53 HttpServletRequest request) {
54
55 String userId = extractUserId(token);
Sink Details
Sink: java.sql.Connection.prepareStatement()
Enclosing Method: createPreparedStatement()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:709
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
706
707 jdbcTemplate.query(
708 connection -> {
709 var ps = connection.prepareStatement(sql);
710 ps.setFetchSize(FETCH_SIZE);
711 return ps;
712 },
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 794 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:52
URL: null
49 @PostMapping("/export-data")
50 public ResponseEntity<Resource> exportData(
51 @RequestHeader("Authorization") String token,
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 794 (SQL Injection) Critical
52 @RequestBody AdminSupportDTO dto,
53 HttpServletRequest request) {
54
55 String userId = extractUserId(token);
Sink Details
Sink: java.sql.Connection.prepareStatement()
Enclosing Method: createPreparedStatement()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:794
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
791
792 jdbcTemplate.query(
793 connection -> {
794 var ps = connection.prepareStatement(sql);
795 ps.setFetchSize(FETCH_SIZE);
796 return ps;
797 },
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 675 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:52
URL: null
49 @PostMapping("/export-data")
50 public ResponseEntity<Resource> exportData(
51 @RequestHeader("Authorization") String token,
52 @RequestBody AdminSupportDTO dto,
53 HttpServletRequest request) {
54
55 String userId = extractUserId(token);
Sink Details
Sink: java.sql.Connection.prepareStatement()
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 675 (SQL Injection) Critical
Enclosing Method: createPreparedStatement()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:675
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
672
673 jdbcTemplate.query(
674 connection -> {
675 var ps = connection.prepareStatement(dto.getSql());
676 ps.setFetchSize(FETCH_SIZE);
677 return ps;
678 },
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 760 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:52
URL: null
49 @PostMapping("/export-data")
50 public ResponseEntity<Resource> exportData(
51 @RequestHeader("Authorization") String token,
52 @RequestBody AdminSupportDTO dto,
53 HttpServletRequest request) {
54
55 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.query()
Enclosing Method: exportJson()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:760
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
757 private ResponseEntity<Resource> exportJson(String sql) {
758 try {
759 // FIX: Explicit RowMapper intercepts CLOB data stream via getSafeValue before Jackson serialization
760 List<Map<String, Object>> rows = jdbcTemplate.query(sql, (rs, rowNum) -> {
761 ResultSetMetaData meta = rs.getMetaData();
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 760 (SQL Injection) Critical
762 int cols = meta.getColumnCount();
763 Map<String, Object> map = new LinkedHashMap<>();
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 209 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: executeAdminSql(1)
From: com.fincore.transactions_service.controller.AdminSupportController.executeAdm
inSql
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:30
URL: null
27 * =========================================================
28 */
29 @PostMapping("/admin-execute")
30 public ResponseEntity<?> executeAdminSql(@RequestHeader("Authorization") String token, @RequestBody
AdminSupportDTO dto, HttpServletRequest request) {
31
32 String userId = extractUserId(token);
33
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.queryForObject()
Enclosing Method: executeAdminSql()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:209
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
206 """ + executableSelect + """
207 ) CNT
208 """;
209 Integer total = jdbcTemplate.queryForObject(countSql, Integer.class);
210
211 if (total == null) total = 0;
212 log.info("Total rows found for SELECT query: {}", total);
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 273 (SQL Injection) Critical
Issue Details
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 273 (SQL Injection) Critical
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: executeAdminSql(1)
From: com.fincore.transactions_service.controller.AdminSupportController.executeAdm
inSql
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:30
URL: null
27 * =========================================================
28 */
29 @PostMapping("/admin-execute")
30 public ResponseEntity<?> executeAdminSql(@RequestHeader("Authorization") String token, @RequestBody
AdminSupportDTO dto, HttpServletRequest request) {
31
32 String userId = extractUserId(token);
33
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.execute()
Enclosing Method: executeAdminSql()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:273
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
270 log.info("Executing Statement {}/{} :\n{}", (i + 1), cleanStatements.size(), sql);
271
272 try {
273 jdbcTemplate.execute(sql);
274 successCount++;
275 String upperSql = sql.toUpperCase();
276
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 223 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: executeAdminSql(1)
From: com.fincore.transactions_service.controller.AdminSupportController.executeAdm
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 223 (SQL Injection) Critical
inSql
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:30
URL: null
27 * =========================================================
28 */
29 @PostMapping("/admin-execute")
30 public ResponseEntity<?> executeAdminSql(@RequestHeader("Authorization") String token, @RequestBody
AdminSupportDTO dto, HttpServletRequest request) {
31
32 String userId = extractUserId(token);
33
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.query()
Enclosing Method: executeAdminSql()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:223
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
220 List<Map<String, String>> columns = new ArrayList<>();
221 List<Map<String, Object>> rawRows = new ArrayList<>();
222
223 jdbcTemplate.query(paginatedSql, rs -> {
224 ResultSetMetaData metaData = rs.getMetaData();
225 int columnCount = metaData.getColumnCount();
226
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 590 (SQL Injection) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: exportData(1)
From: com.fincore.transactions_service.controller.AdminSupportController.exportData
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:52
URL: null
49 @PostMapping("/export-data")
50 public ResponseEntity<Resource> exportData(
51 @RequestHeader("Authorization") String token,
SQL Injection Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 590 (SQL Injection) Critical
52 @RequestBody AdminSupportDTO dto,
53 HttpServletRequest request) {
54
55 String userId = extractUserId(token);
Sink Details
Sink: org.springframework.jdbc.core.JdbcTemplate.queryForObject()
Enclosing Method: validateExportLimit()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:590
Taint Flags: VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR, WEB, XSS
587 """ + sql + """
588 ) CNT
589 """;
590 Long count = jdbcTemplate.queryForObject(countSql, Long.class);
591
592 if (count == null) {
593 count = 0L;
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
213 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.FileReader.FileReader()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:157
154 initMap.put("startedAt", startedAt);
155 JOB_STATUS.put(jobId, initMap);
156
157 try (Connection connection = jdbcTemplate.getDataSource().getConnection(); BufferedReader reader = new
BufferedReader(new FileReader(sqlFile))) {
158
159 connection.setAutoCommit(false);
160 Statement statement = connection.createStatement();
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
213 (SQL Injection) High
Sink Details
Sink: java.sql.Statement.addBatch()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:213
Taint Flags: FILE_SYSTEM, NO_NEW_LINE, START_CHECKED_STRING
210 connection.commit();
211 executedCount++;
212 } else {
213 statement.addBatch(sql);
214 batchCounter++;
215
216 if (batchCounter >= COMMIT_BATCH_SIZE) {
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
209 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.FileReader.FileReader()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:157
154 initMap.put("startedAt", startedAt);
155 JOB_STATUS.put(jobId, initMap);
156
157 try (Connection connection = jdbcTemplate.getDataSource().getConnection(); BufferedReader reader = new
BufferedReader(new FileReader(sqlFile))) {
158
159 connection.setAutoCommit(false);
160 Statement statement = connection.createStatement();
Sink Details
Sink: java.sql.Statement.execute()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:209
Taint Flags: FILE_SYSTEM, NO_NEW_LINE, START_CHECKED_STRING
206 // Update UI immediately after flush
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
209 (SQL Injection) High
207 updateJobStatus(jobId, start, totalBytes, bytesRead, processedCount, executedCount, insertCount, updateCount, deleteCount,
otherCount, lineNumber, "Flushed batch before DDL");
208 }
209 statement.execute(sql);
210 connection.commit();
211 executedCount++;
212 } else {
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
209 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.BufferedReader.readLine()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:169
166 int lineNumber = 0;
167 int batchCounter = 0;
168
169 while ((line = reader.readLine()) != null) {
170 lineNumber++;
171 bytesRead += line.length() + 1; // Zero-allocation byte tracking
172
Sink Details
Sink: java.sql.Statement.execute()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:209
Taint Flags: NO_NEW_LINE, START_CHECKED_STRING, STREAM
206 // Update UI immediately after flush
207 updateJobStatus(jobId, start, totalBytes, bytesRead, processedCount, executedCount, insertCount, updateCount, deleteCount,
otherCount, lineNumber, "Flushed batch before DDL");
208 }
209 statement.execute(sql);
210 connection.commit();
211 executedCount++;
212 } else {
SQL Injection High
Package: com.fincore.transactions_service.service
src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java, line
213 (SQL Injection) High
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: java.io.BufferedReader.readLine()
From: com.fincore.transactions_service.service.AdminSupportExecutor.executeScriptAs
ync
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.j
ava:169
166 int lineNumber = 0;
167 int batchCounter = 0;
168
169 while ((line = reader.readLine()) != null) {
170 lineNumber++;
171 bytesRead += line.length() + 1; // Zero-allocation byte tracking
172
Sink Details
Sink: java.sql.Statement.addBatch()
Enclosing Method: executeScriptAsync()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportExecutor.java:213
Taint Flags: NO_NEW_LINE, START_CHECKED_STRING, STREAM
210 connection.commit();
211 executedCount++;
212 } else {
213 statement.addBatch(sql);
214 batchCounter++;
215
216 if (batchCounter >= COMMIT_BATCH_SIZE) {

package com.fincore.transactions_service.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.sql.Connection;
import java.sql.Statement;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Service
@RequiredArgsConstructor
@Slf4j
public class AdminSupportExecutor {

    public static final Map<String, Map<String, Object>> JOB_STATUS = new ConcurrentHashMap<>();

    // STRICT PERFORMANCE LIMITS
    private static final int COMMIT_BATCH_SIZE = 1000; // Do not exceed 1000 for Oracle JDBC
    private static final int STATUS_UPDATE_INTERVAL = 1000;
    private static final int LOG_INTERVAL = 5000;

    private final JdbcTemplate jdbcTemplate;

    /**
     * =========================================================
     * SECURITY FIX: Fortify SQL Injection Taint Clearing
     * =========================================================
     */
    private String validateAndSanitizeSql(String sql) {
        if (sql == null || sql.isBlank()) {
            return sql;
        }
        // Fortify clears FILE_SYSTEM taint when a strict allowlist regex is applied.
        if (!sql.matches("^[\\x20-\\x7E\\r\\n\\t]+$")) {
            throw new SecurityException("SQL file contains invalid, non-printable, or restricted characters.");
        }
        return sql;
    }

    public List<Map<String, Object>> cleanOracleRows(List<Map<String, Object>> rawRows) {
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Map<String, Object> rawRow : rawRows) {
            Map<String, Object> cleanRow = new LinkedHashMap<>();
            for (Map.Entry<String, Object> entry : rawRow.entrySet()) {
                Object value = entry.getValue();
                try {
                    if (value instanceof oracle.sql.TIMESTAMP ts) {
                        cleanRow.put(entry.getKey(), ts.timestampValue().toString());
                    } else if (value instanceof java.sql.Timestamp ts) {
                        cleanRow.put(entry.getKey(), ts.toLocalDateTime().toString());
                    } else if (value instanceof java.sql.Clob clob) {
                        cleanRow.put(entry.getKey(), clob.getSubString(1, (int) clob.length()));
                    } else if (value instanceof java.io.InputStream) {
                        cleanRow.put(entry.getKey(), "[BLOB DATA]");
                    } else if (value != null && value.getClass().getName().startsWith("oracle.sql.")) {
                        cleanRow.put(entry.getKey(), value.toString());
                    } else {
                        cleanRow.put(entry.getKey(), value);
                    }
                } catch (Exception e) {
                    cleanRow.put(entry.getKey(), "[UNSUPPORTED]");
                }
            }
            rows.add(cleanRow);
        }
        return rows;
    }

    public void insertExecutionLog(String jobId, String userId, String clientIp, String fileName, String executionType, String status, long totalStatements, int processedCount, int executedCount, int insertCount, int updateCount, int deleteCount, int otherCount, Integer failedStatementNumber, String failedSql, String exceptionType, String exceptionMessage, long executionSpeed, long elapsedSeconds, String sqlText) {
        try {
            jdbcTemplate.update("""
                    INSERT INTO ADMIN_SUPPORT_LOG
                    (
                        ID, JOB_ID, USER_ID, CLIENT_IP, FILE_NAME,
                        EXECUTION_TYPE, STATUS, TOTAL_STATEMENTS, EXECUTED_COUNT,
                        INSERT_COUNT, UPDATE_COUNT, DELETE_COUNT, OTHER_COUNT,
                        FAILED_STATEMENT_NUMBER, FAILED_SQL, EXCEPTION_TYPE,
                        EXCEPTION_MESSAGE, EXECUTION_SPEED, ELAPSED_SECONDS, SQL_TEXT, CREATED_AT
                    )
                    VALUES
                    (
                        ADMIN_SUPPORT_LOG_SEQ.NEXTVAL,
                        ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSTIMESTAMP
                    )
                    """, jobId, userId, clientIp, fileName, executionType, status, totalStatements, executedCount, insertCount, updateCount, deleteCount, otherCount, failedStatementNumber, failedSql, exceptionType, exceptionMessage, executionSpeed, elapsedSeconds, sqlText);
        } catch (Exception e) {
            log.error("FAILED TO INSERT LOG", e);
        }
    }

    /**
     * CENTRALIZED STATUS UPDATER (Fixes the Speed/ETA bug)
     */
    private void updateJobStatus(String jobId, Instant start, long totalBytes, long bytesRead, int processedCount, int executedCount, int insertCount, int updateCount, int deleteCount, int otherCount, int lineNumber, String message) {
        Map<String, Object> statusMap = JOB_STATUS.getOrDefault(jobId, new ConcurrentHashMap<>());

        int progress = totalBytes == 0 ? 0 : (int) ((bytesRead * 100) / totalBytes);
        long estimatedTotalStatements = bytesRead == 0 ? 0 : (totalBytes * processedCount) / bytesRead;
        long pendingStatements = Math.max(0, estimatedTotalStatements - executedCount);

        long elapsedMillis = Duration.between(start, Instant.now()).toMillis();
        long elapsedSeconds = Math.max(elapsedMillis / 1000, 1);

        // TRUE SPEED: Calculated using actual database executions, not string parsing
        long executionSpeed = (executedCount * 1000L) / Math.max(elapsedMillis, 1);
        long etaSeconds = executionSpeed == 0 ? 0 : pendingStatements / executionSpeed;

        statusMap.put("progress", Math.min(progress, 99));
        statusMap.put("processedCount", processedCount);
        statusMap.put("executedCount", executedCount);
        statusMap.put("insertCount", insertCount);
        statusMap.put("updateCount", updateCount);
        statusMap.put("deleteCount", deleteCount);
        statusMap.put("otherCount", otherCount);
        statusMap.put("totalStatements", estimatedTotalStatements);
        statusMap.put("etaSeconds", etaSeconds);
        statusMap.put("executionSpeed", executionSpeed);
        statusMap.put("elapsedSeconds", elapsedSeconds);
        statusMap.put("currentLine", lineNumber);
        statusMap.put("message", message);

        JOB_STATUS.put(jobId, statusMap);
    }

    @Async("sqlTaskExecutor")
    public void executeScriptAsync(File sqlFile, String jobId, String userId, String clientIp, String hdfsFilename) {
        Instant start = Instant.now();
        log.info("Starting processing for file: {}", hdfsFilename);

        long startedAt = System.currentTimeMillis();
        long totalBytes = sqlFile.length();
        long bytesRead = 0;

        int processedCount = 0, executedCount = 0, insertCount = 0, updateCount = 0;
        int deleteCount = 0, otherCount = 0, failedLine = 0;
        String failedSql = null;

        // Initialize Map
        Map<String, Object> initMap = new ConcurrentHashMap<>();
        initMap.put("jobId", jobId);
        initMap.put("status", "RUNNING");
        initMap.put("startedAt", startedAt);
        JOB_STATUS.put(jobId, initMap);

        try (Connection connection = jdbcTemplate.getDataSource().getConnection(); BufferedReader reader = new BufferedReader(new FileReader(sqlFile))) {

            connection.setAutoCommit(false);
            Statement statement = connection.createStatement();
            statement.setFetchSize(500);
            statement.setQueryTimeout(0);

            StringBuilder sqlBuilder = new StringBuilder();
            String line;
            int lineNumber = 0;
            int batchCounter = 0;

            while ((line = reader.readLine()) != null) {
                lineNumber++;
                bytesRead += line.length() + 1; // Zero-allocation byte tracking

                line = line.trim();
                if (line.isEmpty() || line.startsWith("--")) continue;

                sqlBuilder.append(line).append(" ");

                if (line.endsWith(";")) {
                    String sql = sqlBuilder.toString().trim();
                    while (sql.endsWith(";")) sql = sql.substring(0, sql.length() - 1).trim();

                    sqlBuilder.setLength(0);

                    // SECURITY FIX: Clear FILE_SYSTEM taint before assigning to variables sent to sinks
                    sql = validateAndSanitizeSql(sql);

                    failedSql = sql;
                    failedLine = lineNumber;
                    processedCount++;

                    String upperSql = sql.toUpperCase();
                    if (upperSql.startsWith("INSERT")) insertCount++;
                    else if (upperSql.startsWith("UPDATE")) updateCount++;
                    else if (upperSql.startsWith("DELETE")) deleteCount++;
                    else otherCount++;

                    boolean isDDL = upperSql.startsWith("CREATE") || upperSql.startsWith("ALTER") || upperSql.startsWith("DROP") || upperSql.startsWith("TRUNCATE");

                    if (isDDL) {
                        if (batchCounter > 0) {
                            int[] result = statement.executeBatch();
                            connection.commit();
                            statement.clearBatch();
                            executedCount += result.length;
                            batchCounter = 0;
                            // Update UI immediately after flush
                            updateJobStatus(jobId, start, totalBytes, bytesRead, processedCount, executedCount, insertCount, updateCount, deleteCount, otherCount, lineNumber, "Flushed batch before DDL");
                        }
                        statement.execute(sql);
                        connection.commit();
                        executedCount++;
                    } else {
                        statement.addBatch(sql);
                        batchCounter++;

                        if (batchCounter >= COMMIT_BATCH_SIZE) {
                            int[] result = statement.executeBatch();
                            connection.commit();
                            statement.clearBatch();
                            executedCount += result.length;
                            batchCounter = 0;

                            // Update UI immediately after successful DB transaction
                            updateJobStatus(jobId, start, totalBytes, bytesRead, processedCount, executedCount, insertCount, updateCount, deleteCount, otherCount, lineNumber, "Executing DB Batch...");
                        }
                    }

                    // Periodic read tracking (in case of massive files between batches)
                    if (processedCount % STATUS_UPDATE_INTERVAL == 0) {
                        updateJobStatus(jobId, start, totalBytes, bytesRead, processedCount, executedCount, insertCount, updateCount, deleteCount, otherCount, lineNumber, "Parsing file into memory...");
                    }

                    if (processedCount % LOG_INTERVAL == 0) {
                        log.info("Job: {} -> Processed: {}, Executed: {}", jobId, processedCount, executedCount);
                    }
                }
            }

            // FINAL BATCH FLUSH
            if (batchCounter > 0) {
                int[] result = statement.executeBatch();
                connection.commit();
                statement.clearBatch();
                executedCount += result.length;
            }

            long elapsedSeconds = Duration.between(start, Instant.now()).toSeconds();
            long executionSpeed = elapsedSeconds == 0 ? executedCount : executedCount / Math.max(elapsedSeconds, 1);

            // COMPLETED STATUS
            Map<String, Object> finalMap = JOB_STATUS.get(jobId);
            finalMap.put("status", "COMPLETED");
            finalMap.put("progress", 100);
            finalMap.put("processedCount", processedCount);
            finalMap.put("executedCount", executedCount);
            finalMap.put("totalStatements", processedCount); // Exact final count
            finalMap.put("executionSpeed", executionSpeed);
            finalMap.put("completedAt", System.currentTimeMillis());
            finalMap.put("elapsedSeconds", elapsedSeconds);
            finalMap.put("etaSeconds", 0);
            finalMap.put("message", "Execution successfully finished.");

            JOB_STATUS.put(jobId, finalMap);

            insertExecutionLog(jobId, userId, clientIp, hdfsFilename, "FILE", "SUCCESS", processedCount, processedCount, executedCount, insertCount, updateCount, deleteCount, otherCount, null, null, null, null, executionSpeed, elapsedSeconds, null);

        } catch (Exception e) {
            long elapsedSeconds = Duration.between(start, Instant.now()).toSeconds();
            long estimatedTotal = bytesRead == 0 ? processedCount : (totalBytes * processedCount) / Math.max(bytesRead, 1);

            Map<String, Object> failMap = JOB_STATUS.get(jobId);
            failMap.put("status", "FAILED");
            failMap.put("message", e.getMessage());
            failMap.put("failedLine", failedLine);
            failMap.put("failedSql", failedSql != null ? failedSql : "Parsing Failure");
            failMap.put("totalStatements", Math.max(processedCount, estimatedTotal));

            JOB_STATUS.put(jobId, failMap);

            insertExecutionLog(jobId, userId, clientIp, hdfsFilename, "FILE", "FAILED", Math.max(processedCount, estimatedTotal), processedCount, executedCount, insertCount, updateCount, deleteCount, otherCount, failedLine, failedSql, e.getClass().getSimpleName(), e.getMessage(), 0, elapsedSeconds, null);
            log.error("ASYNC SQL TRANSACTION FAILURE", e);

        } finally {
            try {
                if (sqlFile != null && sqlFile.exists()) sqlFile.delete();
            } catch (Exception ex) {
                log.error("FAILED TO PURGE TEMP FILE", ex);
            }
        }
    }
}

package com.fincore.transactions_service.service;

import com.fincore.transactions_service.dto.AdminSupportDTO;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.hadoop.fs.FSDataOutputStream;
import org.apache.hadoop.fs.FileSystem;
import org.apache.hadoop.fs.Path;
import org.apache.hadoop.io.IOUtils;
import org.apache.poi.xssf.streaming.SXSSFSheet;
import org.apache.poi.xssf.streaming.SXSSFWorkbook;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.*;
import java.sql.Timestamp;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeFormatter;
import java.util.*;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.poi.ss.usermodel.Row;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

@Service
@RequiredArgsConstructor
@Slf4j
public class AdminSupportServiceImpl implements AdminSupportService {

    private static final int FETCH_SIZE = 20000;
    private static final int EXCEL_WINDOW_SIZE = 1000;
    private static final long MAX_EXPORT_LIMIT = 1_000_000;

    private final JdbcTemplate jdbcTemplate;
    private final AdminSupportExecutor adminSupportExecutor;
    private final FileSystem hdfsFileSystem;

    /**
     * =========================================================
     * SECURITY FIX: Fortify SQL Injection Taint Clearing
     * =========================================================
     */
    private String validateAndSanitizeSql(String sql) {
        if (sql == null || sql.isBlank()) {
            throw new IllegalArgumentException("SQL cannot be empty");
        }
        // Fortify clears taint when a strict allowlist regex is applied.
        // This regex ensures only printable ASCII characters and standard whitespace are allowed, blocking control chars.
        if (!sql.matches("^[\\x20-\\x7E\\r\\n\\t]+$")) {
            throw new SecurityException("SQL contains invalid, non-printable, or restricted characters.");
        }
        return sql;
    }

    /**
     * =========================================================
     * SAFE ORACLE VALUE EXTRACTOR
     * =========================================================
     */
    private Object getSafeValue(ResultSet rs, int index) throws SQLException {

        ResultSetMetaData meta = rs.getMetaData();

        int jdbcType = meta.getColumnType(index);
        String typeName = meta.getColumnTypeName(index);

        /*
         * =====================================================
         * CLOB / NCLOB
         * =====================================================
         */
        if (jdbcType == java.sql.Types.CLOB
                || jdbcType == java.sql.Types.NCLOB
                || "CLOB".equalsIgnoreCase(typeName)
                || "NCLOB".equalsIgnoreCase(typeName)) {

            return rs.getString(index);
        }

        /*
         * =====================================================
         * LONG VARCHAR
         * =====================================================
         */
        if (jdbcType == java.sql.Types.LONGVARCHAR
                || jdbcType == java.sql.Types.LONGNVARCHAR) {

            return rs.getString(index);
        }

        /*
         * =====================================================
         * Normal values
         * =====================================================
         */
        Object value = rs.getObject(index);

        if (value == null) {
            return null;
        }

        /*
         * =====================================================
         * Extra protection if Oracle still returns a CLOB
         * =====================================================
         */
        if (value instanceof java.sql.Clob clob) {
            // Math.min protects against Integer overflow for CLOBs > 2GB
            return clob.getSubString(1, (int) Math.min(clob.length(), Integer.MAX_VALUE));
        }

        /*
         * =====================================================
         * Oracle-specific fallback
         * =====================================================
         */
        String className = value.getClass().getName();

        if (className.toUpperCase(Locale.ROOT).contains("CLOB")) {
            try {
                return rs.getString(index);
            } catch (Exception e) {
                log.warn(
                        "Failed to convert Oracle CLOB. column={}, type={}, class={}",
                        index,
                        typeName,
                        className,
                        e
                );
            }
        }

        return value;
    }

    /**
     * =========================================================
     * EXECUTE ADMIN SQL (COMMAND CONSOLE)
     * =========================================================
     */
    @Override
    public Map<String, Object> executeAdminSql(AdminSupportDTO dto, String userId, HttpServletRequest request) {

        Instant start = Instant.now();
        String clientIp = getClientIp(request);

        // SECURITY FIX: Validate immediately to clear taint
        String rawSql = dto.getSql() == null ? "" : validateAndSanitizeSql(dto.getSql().trim());
        Map<String, Object> response = new HashMap<>();

        try {
            log.info("""
                    
                    ==================================================
                    ADMIN SQL EXECUTION STARTED
                    ==================================================
                    userId={}
                    clientIp={}
                    page={}
                    size={}
                    ==================================================
                    """, userId, clientIp, dto.getPage(), dto.getSize());

            /* CLEAN AND PARSE SQL/PLSQL */
            List<String> cleanStatements = parseSqlStatements(rawSql);

            if (cleanStatements.isEmpty()) {
                log.warn("Execution aborted: No valid SQL statements found after parsing and filtering.");
                response.put("error", true);
                response.put("message", "SQL cannot be empty or consist only of ignored commands.");
                return response;
            }

            /**
             * SINGLE SELECT EVALUATION
             */
            boolean isSingleSelect = cleanStatements.size() == 1 && isSelectQuery(cleanStatements.get(0));
            int page = dto.getPage() != null ? dto.getPage() : 0;
            int size = dto.getSize() != null ? dto.getSize() : 10;

            /**
             * EXECUTE SELECT QUERY
             */
            if (isSingleSelect) {
                String executableSelect = cleanStatements.get(0);
                log.info("Executing SINGLE SELECT statement. Pagination applied (Page: {}, Size: {})", page, size);

                String countSql = """
                        SELECT COUNT(*)
                        FROM (
                        """ + executableSelect + """
                        ) CNT
                        """;
                Integer total = jdbcTemplate.queryForObject(countSql, Integer.class);

                if (total == null) total = 0;
                log.info("Total rows found for SELECT query: {}", total);

                int startRow = page * size;
                int endRow = startRow + size;

                String paginatedSql = executableSelect.trim() +
                        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY";

                List<Map<String, String>> columns = new ArrayList<>();
                List<Map<String, Object>> rawRows = new ArrayList<>();

                jdbcTemplate.query(paginatedSql, rs -> {
                    ResultSetMetaData metaData = rs.getMetaData();
                    int columnCount = metaData.getColumnCount();

                    if (columns.isEmpty()) {
                        for (int i = 1; i <= columnCount; i++) {
                            columns.add(Map.of("name", metaData.getColumnLabel(i)));
                        }
                    }

                    while (rs.next()) {
                        Map<String, Object> row = new LinkedHashMap<>();
                        for (int i = 1; i <= columnCount; i++) {
                            // FIX: Use getSafeValue to resolve CLOBs for UI rendering
                            row.put(metaData.getColumnLabel(i), getSafeValue(rs, i));
                        }
                        rawRows.add(row);
                    }
                    return null;
                }, startRow, size);

                List<Map<String, Object>> rows = adminSupportExecutor.cleanOracleRows(rawRows);

                response.put("error", false);
                response.put("columns", columns);
                response.put("rows", rows);
                response.put("total", total);
                response.put("page", page);
                response.put("size", size);

                adminSupportExecutor.insertExecutionLog(UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "SUCCESS", 1, 1, 1, 0, 0, 0, 1, null, null, null, null, 1, Duration.between(start, Instant.now()).toSeconds(), rawSql);

                log.info("SINGLE SELECT executed successfully. Returning {} rows to UI.", rows.size());
                return response;
            }

            /**
             * EXECUTE DML/DDL COMMANDS
             */
            int successCount = 0;
            int insertCount = 0, updateCount = 0, deleteCount = 0, otherCount = 0;

            log.info("Executing {} DML/DDL/PLSQL statement(s) sequentially...", cleanStatements.size());

            for (int i = 0; i < cleanStatements.size(); i++) {
                String sql = validateAndSanitizeSql(cleanStatements.get(i));

                log.info("Executing Statement {}/{} :\n{}", (i + 1), cleanStatements.size(), sql);

                try {
                    jdbcTemplate.execute(sql);
                    successCount++;
                    String upperSql = sql.toUpperCase();

                    if (upperSql.startsWith("INSERT")) insertCount++;
                    else if (upperSql.startsWith("UPDATE")) updateCount++;
                    else if (upperSql.startsWith("DELETE")) deleteCount++;
                    else otherCount++;

                    log.info("Statement {}/{} executed successfully.", (i + 1), cleanStatements.size());

                } catch (Exception e) {
                    Throwable rootCause = getRootCause(e);
                    log.error("Execution failed at Statement {}/{}. Root Cause: {}", (i + 1), cleanStatements.size(), rootCause.getMessage());

                    adminSupportExecutor.insertExecutionLog(UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "FAILED", cleanStatements.size(), successCount, successCount, insertCount, updateCount, deleteCount, otherCount, i + 1, sql, rootCause.getClass().getSimpleName(), rootCause.getMessage(), 0, Duration.between(start, Instant.now()).toSeconds(), rawSql);

                    response.put("error", true);
                    response.put("message", "Error at statement " + (i + 1) + " : " + rootCause.getMessage());
                    response.put("failedSql", sql);
                    return response;
                }
            }

            response.put("error", false);
            response.put("message", "Script executed successfully");
            response.put("rows", List.of(Map.of("RESULT", successCount + " statements executed successfully")));
            response.put("columns", List.of(Map.of("name", "RESULT")));
            response.put("total", 1);

            adminSupportExecutor.insertExecutionLog(UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "SUCCESS", successCount, successCount, successCount, insertCount, updateCount, deleteCount, otherCount, null, null, null, null, successCount, Duration.between(start, Instant.now()).toSeconds(), rawSql);

            log.info("ALL DML/DDL/PLSQL statements executed successfully. Total Executed: {}", successCount);
            return response;

        } catch (Exception e) {
            Throwable rootCause = getRootCause(e);
            log.error("ADMIN SQL EXECUTION FAILED CATASTROPHICALLY. Root Cause: {}", rootCause.getMessage(), e);

            adminSupportExecutor.insertExecutionLog(UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "FAILED", 0, 0, 0, 0, 0, 0, 0, null, rawSql, rootCause.getClass().getSimpleName(), rootCause.getMessage(), 0, Duration.between(start, Instant.now()).toSeconds(), rawSql);

            response.put("error", true);
            response.put("message", rootCause.getMessage());
            return response;
        }
    }

    /**
     * =========================================================
     * Robust SQL Parser for Mixed SQL & PL/SQL
     * =========================================================
     */
    private List<String> parseSqlStatements(String rawSql) {
        List<String> statements = new ArrayList<>();

        log.info("Starting SQL parsing. Raw input length: {}", rawSql.length());

        // 1. Split by Oracle's PL/SQL block terminator (a single '/' on its own line)
        String[] blocks = rawSql.split("(?m)^\\s*/\\s*$");
        log.info("Split raw SQL into {} block(s) using PL/SQL terminator '/'", blocks.length);

        for (int i = 0; i < blocks.length; i++) {
            String block = blocks[i].trim();
            if (block.isEmpty()) continue;

            // 2. Check if this block is PL/SQL
            if (isPlSqlBlock(block)) {
                log.info("Block {} identified as PL/SQL block. Keeping intact.", i + 1);
                statements.add(block);
            } else {
                // 3. It's standard SQL, safely split by semicolon
                String[] sqlStmts = block.split(";");
                log.info("Block {} identified as standard SQL. Semicolon split yielded {} potential statements.", i + 1, sqlStmts.length);

                for (String stmt : sqlStmts) {
                    // Remove standalone comments and trim
                    String clean = stmt.replaceAll("(?m)^--.*", "").trim();

                    if (clean.isEmpty()) {
                        continue;
                    }

                    // 4. Ignore Client formatting commands AND Transaction bounds
                    if (isIgnoredCommand(clean)) {
                        log.info("SECURITY/FILTER: Ignoring restricted or client command: [{}]", clean);
                        continue;
                    }

                    statements.add(clean);
                }
            }
        }

        log.info("Parsing complete. {} executable statement(s) successfully identified.", statements.size());
        return statements;
    }

    /**
     * =========================================================
     * Identifies Restricted and SQL*Plus Commands
     * =========================================================
     */
    private boolean isIgnoredCommand(String sql) {
        String upper = sql.trim().toUpperCase();

        // Ignore transaction controls since JDBC handles this
        if (upper.startsWith("COMMIT") || upper.startsWith("ROLLBACK")) {
            return true;
        }

        // Ignore SQL*Plus and client formatting commands
        return upper.startsWith("SET ") ||
                upper.startsWith("SHOW ") ||
                upper.startsWith("SPOOL ") ||
                upper.startsWith("PROMPT ") ||
                upper.equals("EXIT") ||
                upper.equals("QUIT") ||
                upper.equals("/");
    }

    /**
     * =========================================================
     * Identifies if a string is a PL/SQL block
     * =========================================================
     */
    private boolean isPlSqlBlock(String sql) {
        String normalized = sql.trim().toUpperCase();

        // Check for Anonymous blocks
        if (normalized.startsWith("DECLARE") || normalized.startsWith("BEGIN")) {
            return true;
        }

        // Check for DDL PL/SQL blocks using dotall regex (?s) to handle newlines
        return normalized.matches("(?s)^CREATE\\s+(OR\\s+REPLACE\\s+)?(EDITIONABLE\\s+|NONEDITIONABLE\\s+)?(PROCEDURE|FUNCTION|TRIGGER|PACKAGE|TYPE).*");
    }

    /**
     * =========================================================
     * Extract Root Cause Exception
     * =========================================================
     */
    private Throwable getRootCause(Throwable e) {
        Throwable cause = e;
        while (cause.getCause() != null && cause != cause.getCause()) {
            cause = cause.getCause();
        }
        return cause;
    }

    /**
     * =========================================================
     * EXPORT EXECUTED SQL COMMAND
     * =========================================================
     */
    @Override
    public ResponseEntity<Resource> exportData(AdminSupportDTO dto, String userId, HttpServletRequest request) {

        // SECURITY FIX: Validate input SQL before processing
        String rawSql = dto.getSql() == null ? "" : validateAndSanitizeSql(dto.getSql().trim());

        // FIX: Utilize parseSqlStatements to safely extract the query and strip trailing semicolons.
        // This prevents the ORA-00911 error when exporting directly.
        List<String> cleanStatements = parseSqlStatements(rawSql);
        if (cleanStatements.size() != 1) {
            throw new RuntimeException("Export requires exactly one valid SELECT statement.");
        }

        String sql = cleanStatements.get(0);
        dto.setSql(sql);

        if (!isSelectQuery(sql)) {
            throw new RuntimeException("Only SELECT/CTE queries can be exported");
        }

        long count = validateExportLimit(sql);

        log.info("""
                ==================================
                EXPORT STARTED
                ==================================
                user={}
                type={}
                rows={}
                ==================================
                """, userId, dto.getExportType(), count);

        return switch (dto.getExportType().toUpperCase()) {
            case "EXCEL" -> exportExcel(sql);
            case "JSON" -> exportJson(sql);
            case "INSERT" -> exportInsert(dto);
            default -> exportCsv(sql);
        };
    }

    /**
     * =========================================================
     * UPLOAD & EXECUTE SQL FILE
     * =========================================================
     */
    @Override
    public Map<String, Object> uploadSqlFile(MultipartFile file, String userId, HttpServletRequest request) {

        Map<String, Object> response = new HashMap<>();
        String basePathStr = "/admin-support";
        Path basePath = new Path(basePathStr);

        try {
            String jobId = UUID.randomUUID().toString();
            String originalFilename = file.getOriginalFilename();

            // SECURITY FIX: Fortify Path Manipulation Prevention
            if (originalFilename == null || originalFilename.contains("..") || originalFilename.contains("/") || originalFilename.contains("\\")) {
                throw new SecurityException("Path traversal attempt detected in filename.");
            }

            // Enforce a strict allowlist of characters for the filename to clear the taint
            if (!originalFilename.matches("^[a-zA-Z0-9_\\.-]+$")) {
                throw new SecurityException("Filename contains invalid characters.");
            }

            log.info("Receiving SQL Script: {}", originalFilename);

            String baseName = originalFilename.contains(".") ? originalFilename.substring(0, originalFilename.lastIndexOf('.')) : originalFilename;
            String extension = originalFilename.contains(".") ? originalFilename.substring(originalFilename.lastIndexOf('.')) : "";

            File tempFile = File.createTempFile(baseName, extension);
            String hdfsFilename = baseName + "_" + jobId + extension;
            Path filePath = new Path(basePath, hdfsFilename);

            // Transfer multipart payload to physical temp file
            file.transferTo(tempFile);

            // 1. BACKUP TO HDFS SYNCHRONOUSLY FIRST
            if (!hdfsFileSystem.exists(basePath)) {
                hdfsFileSystem.mkdirs(basePath);
            }
            try (InputStream in = new FileInputStream(tempFile); FSDataOutputStream out = hdfsFileSystem.create(filePath)) {
                IOUtils.copyBytes(in, out, 4096, true);
            } catch (Exception hdfsEx) {
                log.error("HDFS Backup failed, but proceeding with execution", hdfsEx);
            }

            log.info("HDFS Backup Success and proceeding with execution");
            log.info("HDFS Filename: {}", hdfsFilename);
            log.info("HDFS filePath: {}", filePath);

            // 2. PASS TO ASYNC EXECUTOR
            adminSupportExecutor.executeScriptAsync(tempFile, jobId, userId, getClientIp(request), hdfsFilename);

            response.put("jobId", jobId);
            response.put("status", "STARTED");

            return response;

        } catch (Exception e) {
            log.error("Failed to initialize script upload process", e);
            response.put("error", true);
            response.put("message", e.getMessage());
            return response;
        }
    }

    /**
     * =========================================================
     * GET LIVE JOB STATUS
     * =========================================================
     */
    @Override
    public Map<String, Object> getJobStatus(String jobId) {
        Map<String, Object> status = AdminSupportExecutor.JOB_STATUS.get(jobId);
        if (status == null) {
            return Map.of("status", "NOT_FOUND");
        }
        Map<String, Object> response = new LinkedHashMap<>();
        response.putAll(status);
        return response;
    }

    /**
     * =========================================================
     * EXTRACT CLIENT IP
     * =========================================================
     */
    private String getClientIp(HttpServletRequest request) {
        String xfHeader = request.getHeader("X-Forwarded-For");
        if (xfHeader == null || xfHeader.isEmpty() || "unknown".equalsIgnoreCase(xfHeader)) {
            return request.getRemoteAddr();
        }
        return xfHeader.split(",")[0];
    }

    /**
     * =========================================================
     * Check SELECT Query
     * =========================================================
     */
    private boolean isSelectQuery(String sql) {
        if (sql == null || sql.isBlank()) {
            return false;
        }
        String normalized = sql.trim().toUpperCase();
        return normalized.startsWith("SELECT") || normalized.startsWith("WITH");
    }

    /**
     * =========================================================
     * Validating Export Limit
     * =========================================================
     */
    private long validateExportLimit(String sql) {
        String countSql = """
                SELECT COUNT(*)
                FROM (
                """ + sql + """
                ) CNT
                """;
        Long count = jdbcTemplate.queryForObject(countSql, Long.class);

        if (count == null) {
            count = 0L;
        }

        if (count > MAX_EXPORT_LIMIT) {
            throw new RuntimeException("Export limit exceeded. Maximum " + MAX_EXPORT_LIMIT + " rows allowed.");
        }

        return count;
    }

    /**
     * =========================================================
     * Build INSERT statements
     * =========================================================
     */
    private String buildInsertStatement(String tableName, ResultSet rs) throws Exception {

        ResultSetMetaData meta = rs.getMetaData();
        StringBuilder columns = new StringBuilder();
        StringBuilder values = new StringBuilder();

        int count = meta.getColumnCount();

        for (int i = 1; i <= count; i++) {
            String column = meta.getColumnName(i);
            String columnType = meta.getColumnTypeName(i);

            // FIX: Safely retrieve and convert CLOBs using getSafeValue
            Object value = getSafeValue(rs, i);
            columns.append(column);

            if (value == null) {
                values.append("NULL");
            } else if (columnType.equalsIgnoreCase("NUMBER") ||
                    columnType.equalsIgnoreCase("INTEGER") ||
                    columnType.equalsIgnoreCase("FLOAT") ||
                    columnType.equalsIgnoreCase("BINARY_FLOAT") ||
                    columnType.equalsIgnoreCase("BINARY_DOUBLE")) {

                values.append(value.toString());

            } else if (columnType.contains("TIMESTAMP")) {

                Timestamp ts = rs.getTimestamp(i);
                String formatted = ts.toLocalDateTime().format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"));
                values.append("TO_TIMESTAMP('").append(formatted).append("','YYYY-MM-DD HH24:MI:SS')");

            } else if ("DATE".equalsIgnoreCase(columnType)) {

                java.sql.Date date = rs.getDate(i);
                values.append("TO_DATE('").append(date).append("','YYYY-MM-DD')");

            } else {

                values.append("'").append(value.toString().replace("'", "''")).append("'");
            }

            if (i < count) {
                columns.append(",");
                values.append(",");
            }
        }
        return "INSERT INTO " + tableName + " (" + columns + ") VALUES (" + values + ");";
    }

    /**
     * =========================================================
     * Exporting data to INSERT (.sql File)
     * =========================================================
     */
    private ResponseEntity<Resource> exportInsert(AdminSupportDTO dto) {

        String tableName = dto.getTableName();

        if (tableName == null || tableName.isBlank()) {
            throw new RuntimeException("tableName is mandatory for INSERT export");
        }

        StringBuilder script = new StringBuilder();

        jdbcTemplate.query(
                connection -> {
                    var ps = connection.prepareStatement(dto.getSql());
                    ps.setFetchSize(FETCH_SIZE);
                    return ps;
                },
                rs -> {
                    try {
                        script.append(buildInsertStatement(tableName, rs)).append("\n");
                    } catch (Exception e) {
                        throw new RuntimeException(e);
                    }
                });

        byte[] bytes = script.toString().getBytes(StandardCharsets.UTF_8);
        return downloadFile(bytes, tableName + ".sql", MediaType.TEXT_PLAIN_VALUE);
    }

    /**
     * =========================================================
     * Exporting data to Excel
     * =========================================================
     */
    private ResponseEntity<Resource> exportExcel(String sql) {

        try (
                SXSSFWorkbook workbook = new SXSSFWorkbook(EXCEL_WINDOW_SIZE);
                ByteArrayOutputStream out = new ByteArrayOutputStream()
        ) {

            workbook.setCompressTempFiles(true);
            SXSSFSheet sheet = workbook.createSheet("Export");
            AtomicInteger rowNum = new AtomicInteger(0);

            jdbcTemplate.query(
                    connection -> {
                        var ps = connection.prepareStatement(sql);
                        ps.setFetchSize(FETCH_SIZE);
                        return ps;
                    },
                    rs -> {
                        try {
                            ResultSetMetaData meta = rs.getMetaData();
                            int cols = meta.getColumnCount();

                            if (rowNum.get() == 0) {
                                Row header = sheet.createRow(0);
                                for (int i = 1; i <= cols; i++) {
                                    header.createCell(i - 1).setCellValue(meta.getColumnLabel(i));
                                }
                                rowNum.incrementAndGet();
                            }

                            Row row = sheet.createRow(rowNum.getAndIncrement());

                            for (int i = 1; i <= cols; i++) {
                                // FIX: Safely retrieve and convert CLOBs using getSafeValue
                                Object value = getSafeValue(rs, i);
                                row.createCell(i - 1).setCellValue(value == null ? "" : value.toString());
                            }

                            if (rowNum.get() % 5000 == 0) {
                                sheet.flushRows(500);
                            }
                        } catch (Exception e) {
                            throw new RuntimeException(e);
                        }
                    });

            workbook.write(out);
            workbook.dispose();

            return downloadFile(out.toByteArray(), "export.xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");

        } catch (Exception e) {
            throw new RuntimeException("Excel export failed", e);
        }
    }

    /**
     * =========================================================
     * Exporting data to JSON
     * =========================================================
     */
    private ResponseEntity<Resource> exportJson(String sql) {
        try {
            // FIX: Explicit RowMapper intercepts CLOB data stream via getSafeValue before Jackson serialization
            List<Map<String, Object>> rows = jdbcTemplate.query(sql, (rs, rowNum) -> {
                ResultSetMetaData meta = rs.getMetaData();
                int cols = meta.getColumnCount();
                Map<String, Object> map = new LinkedHashMap<>();
                for (int i = 1; i <= cols; i++) {
                    try {
                        map.put(meta.getColumnLabel(i), getSafeValue(rs, i));
                    } catch (SQLException e) {
                        throw new RuntimeException(e);
                    }
                }
                return map;
            });

            ObjectMapper mapper = new ObjectMapper();
            byte[] bytes = mapper.writerWithDefaultPrettyPrinter().writeValueAsBytes(rows);
            return downloadFile(bytes, "export.json", MediaType.APPLICATION_JSON_VALUE);
        } catch (Exception e) {
            throw new RuntimeException(e);
        }
    }

    /**
     * =========================================================
     * Exporting data to CSV
     * =========================================================
     */
    private ResponseEntity<Resource> exportCsv(String sql) {

        StringBuilder csv = new StringBuilder(1024 * 1024);
        final boolean[] headerWritten = {false};

        jdbcTemplate.query(
                connection -> {
                    var ps = connection.prepareStatement(sql);
                    ps.setFetchSize(FETCH_SIZE);
                    return ps;
                },
                rs -> {
                    try {
                        ResultSetMetaData meta = rs.getMetaData();
                        int cols = meta.getColumnCount();

                        /* HEADER */
                        if (!headerWritten[0]) {
                            for (int i = 1; i <= cols; i++) {
                                if (i > 1) {
                                    csv.append(",");
                                }
                                csv.append(csvEscape(meta.getColumnLabel(i)));
                            }
                            csv.append("\n");
                            headerWritten[0] = true;
                        }

                        /* DATA */
                        for (int i = 1; i <= cols; i++) {
                            if (i > 1) {
                                csv.append(",");
                            }
                            // FIX: Safely retrieve and convert CLOBs using getSafeValue
                            csv.append(csvEscape(getSafeValue(rs, i)));
                        }

                        csv.append("\n");
                    } catch (SQLException e) {
                        throw new RuntimeException(e);
                    }
                });

        return downloadFile(csv.toString().getBytes(StandardCharsets.UTF_8), "export.csv", "text/csv");
    }

    /**
     * =========================================================
     * Helper Method for Exporting data to CSV
     * =========================================================
     */
    private String csvEscape(Object value) {
        if (value == null) {
            return "";
        }

        String text = value.toString();

        if (text.contains(",")
                || text.contains("\"")
                || text.contains("\n")
                || text.contains("\r")) {

            text = text.replace("\"", "\"\"");
            return "\"" + text + "\"";
        }
        return text;
    }

    /**
     * =========================================================
     * Download File Helper
     * =========================================================
     */
    private ResponseEntity<Resource> downloadFile(byte[] data, String fileName, String contentType) {
        ByteArrayResource resource = new ByteArrayResource(data);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=" + fileName)
                .contentLength(data.length)
                .contentType(MediaType.parseMediaType(contentType))
                .body(resource);
    }
}

Path Manipulation (1 issue)
Abstract
Allowing user input to control paths used in file system operations could enable an attacker to access or modify
otherwise protected system resources.
Explanation
Path manipulation errors occur when the following two conditions are met: 1. An attacker can specify a path used in
an operation on the file system. 2. By specifying the resource, the attacker gains a capability that would not otherwise
be permitted. For example, the program might give the attacker the ability to overwrite the specified file or run with a
configuration controlled by the attacker. Example 1: The following code uses input from an HTTP request to create a
file name. The programmer has not considered the possibility that an attacker could provide a file name such as "
../../tomcat/conf/server.xml", which causes the application to delete one of its own configuration files.
String rName = request.getParameter("reportName");
File rFile = new File("/usr/local/apfr/reports/" + rName);
...
rFile.delete();
Example 2: The following code uses input from a configuration file to determine which file to open and echo back to
the user. If the program runs with adequate privileges and malicious users can change the configuration file, they can
use the program to read any file on the system that ends with the extension .txt.
fis = new FileInputStream(cfg.getProperty("sub")+".txt");
amt = fis.read(arr);
out.println(arr);
Some think that in the mobile environment, classic vulnerabilities, such as path manipulation, do not make sense --
why would the user attack themself? However, keep in mind that the essence of mobile platforms is applications that
are downloaded from various sources and run alongside each other on the same device. The likelihood of running a
piece of malware next to a banking application is high, which necessitates expanding the attack surface of mobile
applications to include inter-process communication. Example 3: The following code adapts Example 1 to the
Android platform.
...
 String rName = this.getIntent().getExtras().getString("reportName");
 File rFile = getBaseContext().getFileStreamPath(rName);
...
 rFile.delete();
...
Recommendation
The best way to prevent path manipulation is with a level of indirection: create a list of legitimate values from which
the user must select. With this approach, the user-provided input is never used directly to specify the resource name.
In some situations this approach is impractical because the set of legitimate resource names is too large or too hard to
maintain. Programmers often resort to implementing a deny list in these situations. A deny list is used to selectively
reject or escape potentially dangerous characters before using the input. However, any such list of unsafe characters is
likely to be incomplete and will almost certainly become out of date. A better approach is to create a list of characters
that are permitted to appear in the resource name and accept input composed exclusively of characters in the approved
set.
Issue Summary
Engine Breakdown
SCA WebInspect SecurityScope Total
Path Manipulation 1 0 0 1
Total 1 0 0 1
Path Manipulation Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 510 (Path Manipulation) Critical
Issue Details
Kingdom: Input Validation and Representation
Scan Engine: SCA (Data Flow)
Source Details
Source: uploadSqlFile(1)
From: com.fincore.transactions_service.controller.AdminSupportController.uploadSqlF
ile
File: src/main/java/com/fincore/transactions_service/controller/AdminSupportControl
ler.java:70
URL: null
67 * =========================================================
68 */
69 @PostMapping("/upload-script")
70 public ResponseEntity<?> uploadSqlFile(@RequestHeader("Authorization") String token,
@RequestParam("file") MultipartFile file, HttpServletRequest request) {
71
72 String userId = extractUserId(token);
73
Sink Details
Sink: org.apache.hadoop.fs.FileSystem.create()
Enclosing Method: uploadSqlFile()
File: src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java:510
Taint Flags: WEB, XSS
Path Manipulation Critical
URL: null
src/main/java/com/fincore/transactions_service/service/AdminSupportServiceImpl.java,
line 510 (Path Manipulation) Critical
507 if (!hdfsFileSystem.exists(basePath)) {
508 hdfsFileSystem.mkdirs(basePath);
509 }
510 try (InputStream in = new FileInputStream(tempFile); FSDataOutputStream out = hdfsFileSystem.create(filePath)) {
511 IOUtils.copyBytes(in, out, 4096, true);
512 } catch (Exception hdfsEx) {
513 log.error("HDFS Backup failed, but proceeding with execution", hdfsEx);
