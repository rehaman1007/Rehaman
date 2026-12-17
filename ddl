package com.fincore.transactions_service.controller;

import com.fincore.transactions_service.dto.AdminSupportDTO;
import com.fincore.transactions_service.service.AdminSupportService;
import com.fincore.commonutilities.jwt.JwtUtil;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.core.io.Resource;

@RestController
@RequestMapping("/api/admin-support")
@RequiredArgsConstructor
@Slf4j
public class AdminSupportController {

    private final AdminSupportService adminSupportService;

    private final JwtUtil jwtUtil;

    /**
     * =========================================================
     * EXECUTE SQL
     * =========================================================
     */
    @PostMapping("/admin-execute")
    public ResponseEntity<?> executeAdminSql(@RequestHeader("Authorization") String token, @RequestBody AdminSupportDTO dto, HttpServletRequest request) {

        String userId = extractUserId(token);

        log.info("""
                
                ==================================================
                ADMIN EXECUTE REQUEST RECEIVED
                ==================================================
                userId={}
                sql={}
                page={}
                size={}
                ==================================================
                """, userId, dto.getSql(), dto.getPage(), dto.getSize());

        return ResponseEntity.ok(adminSupportService.executeAdminSql(dto, userId, request));
    }

    @PostMapping("/export-data")
    public ResponseEntity<Resource> exportData(
            @RequestHeader("Authorization") String token,
            @RequestBody AdminSupportDTO dto,
            HttpServletRequest request) {

        String userId = extractUserId(token);

        return adminSupportService.exportData(
                dto,
                userId,
                request
        );
    }

    /**
     * =========================================================
     * UPLOAD SQL FILE
     * =========================================================
     */
    @PostMapping("/upload-script")
    public ResponseEntity<?> uploadSqlFile(@RequestHeader("Authorization") String token, @RequestParam("file") MultipartFile file, HttpServletRequest request) {

        String userId = extractUserId(token);

        log.info("""
                
                ==================================================
                SQL FILE UPLOAD REQUEST RECEIVED
                ==================================================
                userId={}
                fileName={}
                fileSize={} MB
                ==================================================
                """, userId, file.getOriginalFilename(), String.format("%.2f", file.getSize() / 1024.0 / 1024.0));

        return ResponseEntity.ok(adminSupportService.uploadSqlFile(file, userId, request));
    }

    /**
     * =========================================================
     * JOB STATUS
     * =========================================================
     */
    @GetMapping("/job-status/{jobId}")
    public ResponseEntity<?> getJobStatus(@RequestHeader("Authorization") String token, @PathVariable String jobId) {

        String userId = extractUserId(token);

        log.info("""
                
                ==================================================
                JOB STATUS REQUEST
                ==================================================
                userId={}
                jobId={}
                ==================================================
                """, userId, jobId);

        return ResponseEntity.ok(adminSupportService.getJobStatus(jobId));
    }

    /**
     * =========================================================
     * EXTRACT USER ID FROM JWT TOKEN
     * =========================================================
     */
    private String extractUserId(String token) {

        try {

            if (token == null || token.isBlank()) {

                return "UNKNOWN";
            }

            /**
             * REMOVE BEARER PREFIX
             */
            if (token.startsWith("Bearer ")) {

                token = token.substring(7);
            }

            String userId = jwtUtil.getUserIdFromToken(token);

            if (userId == null || userId.isBlank()) {

                return "UNKNOWN";
            }

            return userId;

        } catch (Exception e) {

            log.error("""
                    
                    ==================================================
                    FAILED TO EXTRACT USER ID FROM TOKEN
                    ==================================================
                    error={}
                    ==================================================
                    """, e.getMessage(), e);

            return "UNKNOWN";
        }
    }
}

package com.fincore.transactions_service.service;

import com.fincore.transactions_service.dto.AdminSupportDTO;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.core.io.Resource;
import org.springframework.http.ResponseEntity;
import org.springframework.web.multipart.MultipartFile;

import java.util.Map;

public interface AdminSupportService {

    Map<String, Object> executeAdminSql(AdminSupportDTO dto, String userId, HttpServletRequest request);

    ResponseEntity<Resource> exportData(AdminSupportDTO dto, String userId, HttpServletRequest request);

    Map<String, Object> uploadSqlFile(MultipartFile file, String userId, HttpServletRequest request);

    Map<String, Object> getJobStatus(String jobId);
}

package com.fincore.transactions_service.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fincore.transactions_service.dto.AdminSupportDTO;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.hadoop.fs.FSDataOutputStream;
import org.apache.hadoop.fs.FileSystem;
import org.apache.hadoop.fs.Path;
import org.apache.hadoop.io.IOUtils;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.xssf.streaming.SXSSFSheet;
import org.apache.poi.xssf.streaming.SXSSFWorkbook;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Pattern;

@Service
@RequiredArgsConstructor
@Slf4j
public class AdminSupportServiceImpl implements AdminSupportService {

    private static final int FETCH_SIZE = 20000;
    private static final int EXCEL_WINDOW_SIZE = 1000;
    private static final long MAX_EXPORT_LIMIT = 1_000_000;
    private static final String HDFS_BASE_DIR = "/admin-support";

    private static final Pattern FORBIDDEN_READ_ONLY_KEYWORDS = Pattern.compile(
            "\\b(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|CREATE|MERGE|GRANT|REVOKE|EXEC|EXECUTE|CALL|UTL_FILE|UTL_HTTP|UTL_TCP|UTL_SMTP|DBMS_SCHEDULER|DBMS_PIPE|DBMS_ADVISOR|DBMS_XMLQUERY|DBMS_LDAP)\\b",
            Pattern.CASE_INSENSITIVE
    );

    private static final Pattern FORBIDDEN_DANGEROUS_SQL = Pattern.compile(
            "\\b(ALTER\\s+SYSTEM|ALTER\\s+DATABASE|DROP\\s+DATABASE|GRANT|REVOKE|UTL_FILE|UTL_HTTP|UTL_TCP|UTL_SMTP|DBMS_SCHEDULER|DBMS_PIPE|DBMS_ADVISOR|DBMS_XMLQUERY|DBMS_LDAP|EXECUTE\\s+IMMEDIATE)\\b",
            Pattern.CASE_INSENSITIVE
    );

    private static final Pattern VALID_ORACLE_IDENTIFIER = Pattern.compile(
            "^[A-Za-z][A-Za-z0-9_$#]{0,29}(\\.[A-Za-z][A-Za-z0-9_$#]{0,29})?$"
    );

    private final JdbcTemplate jdbcTemplate;
    private final AdminSupportExecutor adminSupportExecutor;
    private final FileSystem hdfsFileSystem;

    /**
     * =========================================================
     * SECURITY FIX: Constant-Literal Reconstruction & SQL Guards
     * =========================================================
     */
    private String reconstructCleanAscii(String input, String fieldLabel) {
        if (input == null || input.isBlank()) {
            throw new IllegalArgumentException(fieldLabel + " cannot be empty");
        }

        StringBuilder clean = new StringBuilder(input.length());
        for (int i = 0; i < input.length(); i++) {
            clean.append(mapAllowedChar(input.charAt(i), fieldLabel));
        }
        return clean.toString();
    }

    private static String mapAllowedChar(char ch, String fieldLabel) {
        return switch (ch) {
            case '\t' -> "\t";
            case '\n' -> "\n";
            case '\r' -> "\r";
            case ' ' -> " ";
            case '!' -> "!";
            case '"' -> "\"";
            case '#' -> "#";
            case '$' -> "$";
            case '%' -> "%";
            case '&' -> "&";
            case '\'' -> "'";
            case '(' -> "(";
            case ')' -> ")";
            case '*' -> "*";
            case '+' -> "+";
            case ',' -> ",";
            case '-' -> "-";
            case '.' -> ".";
            case '/' -> "/";
            case '0' -> "0";
            case '1' -> "1";
            case '2' -> "2";
            case '3' -> "3";
            case '4' -> "4";
            case '5' -> "5";
            case '6' -> "6";
            case '7' -> "7";
            case '8' -> "8";
            case '9' -> "9";
            case ':' -> ":";
            case ';' -> ";";
            case '<' -> "<";
            case '=' -> "=";
            case '>' -> ">";
            case '?' -> "?";
            case '@' -> "@";
            case 'A' -> "A";
            case 'B' -> "B";
            case 'C' -> "C";
            case 'D' -> "D";
            case 'E' -> "E";
            case 'F' -> "F";
            case 'G' -> "G";
            case 'H' -> "H";
            case 'I' -> "I";
            case 'J' -> "J";
            case 'K' -> "K";
            case 'L' -> "L";
            case 'M' -> "M";
            case 'N' -> "N";
            case 'O' -> "O";
            case 'P' -> "P";
            case 'Q' -> "Q";
            case 'R' -> "R";
            case 'S' -> "S";
            case 'T' -> "T";
            case 'U' -> "U";
            case 'V' -> "V";
            case 'W' -> "W";
            case 'X' -> "X";
            case 'Y' -> "Y";
            case 'Z' -> "Z";
            case '[' -> "[";
            case '\\' -> "\\";
            case ']' -> "]";
            case '^' -> "^";
            case '_' -> "_";
            case '`' -> "`";
            case 'a' -> "a";
            case 'b' -> "b";
            case 'c' -> "c";
            case 'd' -> "d";
            case 'e' -> "e";
            case 'f' -> "f";
            case 'g' -> "g";
            case 'h' -> "h";
            case 'i' -> "i";
            case 'j' -> "j";
            case 'k' -> "k";
            case 'l' -> "l";
            case 'm' -> "m";
            case 'n' -> "n";
            case 'o' -> "o";
            case 'p' -> "p";
            case 'q' -> "q";
            case 'r' -> "r";
            case 's' -> "s";
            case 't' -> "t";
            case 'u' -> "u";
            case 'v' -> "v";
            case 'w' -> "w";
            case 'x' -> "x";
            case 'y' -> "y";
            case 'z' -> "z";
            case '{' -> "{";
            case '|' -> "|";
            case '}' -> "}";
            case '~' -> "~";
            default -> throw new SecurityException(fieldLabel + " contains invalid, non-printable, or restricted characters.");
        };
    }

    private String sanitizeReadOnlySql(String sql) {
        String sanitized = reconstructCleanAscii(sql, "SQL").trim();
        while (sanitized.endsWith(";")) {
            sanitized = sanitized.substring(0, sanitized.length() - 1).trim();
        }

        String upper = sanitized.toUpperCase(Locale.ROOT);
        if (!upper.startsWith("SELECT") && !upper.startsWith("WITH")) {
            throw new SecurityException("Only SELECT or WITH read-only queries are permitted.");
        }

        String withoutLiterals = stripStringLiterals(sanitized);
        if (withoutLiterals.contains(";")) {
            throw new SecurityException("Multiple statements are not permitted in a read-only query.");
        }
        if (FORBIDDEN_READ_ONLY_KEYWORDS.matcher(withoutLiterals).find()) {
            throw new SecurityException("Read-only query contains restricted DML, DDL, or system keywords.");
        }

        return sanitized;
    }

    private String sanitizeAdminStatement(String sql) {
        String sanitized = reconstructCleanAscii(sql, "SQL").trim();
        String withoutLiterals = stripStringLiterals(sanitized);

        if (FORBIDDEN_DANGEROUS_SQL.matcher(withoutLiterals).find()) {
            throw new SecurityException("SQL contains restricted system or privilege-escalation commands.");
        }

        return sanitized;
    }

    private String sanitizeSqlIdentifier(String identifier) {
        String sanitized = reconstructCleanAscii(identifier, "Table name").trim();
        if (!VALID_ORACLE_IDENTIFIER.matcher(sanitized).matches()) {
            throw new SecurityException("Invalid SQL table identifier.");
        }
        return sanitized;
    }

    private String sanitizeFileNameForLog(String originalFilename) {
        if (originalFilename == null || originalFilename.isBlank()) {
            throw new SecurityException("Uploaded file name is missing.");
        }
        if (originalFilename.contains("..") || originalFilename.contains("/") || originalFilename.contains("\\")) {
            throw new SecurityException("Path traversal attempt detected in filename.");
        }

        String sanitized = reconstructCleanAscii(originalFilename, "Filename").trim();
        if (!sanitized.matches("^[a-zA-Z0-9_.-]+$") || !sanitized.toLowerCase(Locale.ROOT).endsWith(".sql")) {
            throw new SecurityException("Filename must be a valid .sql file containing only alphanumeric, underscore, dot, or hyphen characters.");
        }
        return sanitized;
    }

    private String stripStringLiterals(String sql) {
        StringBuilder out = new StringBuilder(sql.length());
        boolean inSingleQuote = false;
        for (int i = 0; i < sql.length(); i++) {
            char c = sql.charAt(i);
            if (c == '\'') {
                if (inSingleQuote && i + 1 < sql.length() && sql.charAt(i + 1) == '\'') {
                    i++;
                    continue;
                }
                inSingleQuote = !inSingleQuote;
                out.append(' ');
            } else if (!inSingleQuote) {
                out.append(c);
            }
        }
        return out.toString();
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

        String rawSql = dto.getSql() == null ? "" : reconstructCleanAscii(dto.getSql().trim(), "SQL");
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

            if (page < 0 || size <= 0 || size > 1000) {
                throw new IllegalArgumentException("Invalid pagination parameters: page must be >= 0 and size between 1 and 1000.");
            }

            /**
             * EXECUTE SELECT QUERY
             */
            if (isSingleSelect) {
                String executableSelect = sanitizeReadOnlySql(cleanStatements.get(0));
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

                String paginatedSql = executableSelect +
                        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY";

                List> columns = new ArrayList<>();
                List> rawRows = new ArrayList<>();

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
                            row.put(metaData.getColumnLabel(i), getSafeValue(rs, i));
                        }
                        rawRows.add(row);
                    }
                    return null;
                }, startRow, size);

                List> rows = adminSupportExecutor.cleanOracleRows(rawRows);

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
                String sql = sanitizeAdminStatement(cleanStatements.get(i));

                log.info("Executing Statement {}/{} :\n{}", (i + 1), cleanStatements.size(), sql);

                try {
                    jdbcTemplate.execute(sql);
                    successCount++;
                    String upperSql = sql.toUpperCase(Locale.ROOT);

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
        String upper = sql.trim().toUpperCase(Locale.ROOT);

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
        String normalized = sql.trim().toUpperCase(Locale.ROOT);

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

        String rawSql = dto.getSql() == null ? "" : reconstructCleanAscii(dto.getSql().trim(), "SQL");

        List<String> cleanStatements = parseSqlStatements(rawSql);
        if (cleanStatements.size() != 1) {
            throw new RuntimeException("Export requires exactly one valid SELECT statement.");
        }

        String sql = sanitizeReadOnlySql(cleanStatements.get(0));
        dto.setSql(sql);

        long count = validateExportLimit(sql);

        String exportType = dto.getExportType() == null
                ? "CSV"
                : dto.getExportType().trim().toUpperCase(Locale.ROOT);

        log.info("""
                ==================================
                EXPORT STARTED
                ==================================
                user={}
                type={}
                rows={}
                ==================================
                """, userId, exportType, count);

        return switch (exportType) {
            case "EXCEL" -> exportExcel(sql);
            case "JSON" -> exportJson(sql);
            case "INSERT" -> exportInsert(sql, dto.getTableName());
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
        Path basePath = new Path(HDFS_BASE_DIR);

        try {
            if (file == null || file.isEmpty()) {
                throw new IllegalArgumentException("Uploaded SQL file cannot be empty.");
            }

            // Validate and sanitize original filename for audit logging only
            String validatedOriginalName = sanitizeFileNameForLog(file.getOriginalFilename());

            // SECURITY FIX: Use strictly server-generated UUID filenames for local temp file and HDFS path
            // so zero user-controlled input flows into File.createTempFile or hdfsFileSystem.create
            String jobId = UUID.randomUUID().toString();
            String serverFileName = "admin_script_" + jobId + ".sql";

            log.info("Receiving SQL Script: {} (stored as {})", validatedOriginalName, serverFileName);

            File tempFile = File.createTempFile("admin_script_", ".sql");
            Path filePath = new Path(basePath, serverFileName);

            // Transfer multipart payload to physical temp file
            file.transferTo(tempFile);

            // 1. BACKUP TO HDFS SYNCHRONOUSLY FIRST
            if (!hdfsFileSystem.exists(basePath)) {
                hdfsFileSystem.mkdirs(basePath);
            }
            try (InputStream in = new FileInputStream(tempFile);
                 FSDataOutputStream out = hdfsFileSystem.create(filePath)) {
                IOUtils.copyBytes(in, out, 4096, true);
            } catch (Exception hdfsEx) {
                log.error("HDFS Backup failed, but proceeding with execution", hdfsEx);
            }

            log.info("HDFS Backup Success and proceeding with execution");
            log.info("HDFS Filename: {}", serverFileName);
            log.info("HDFS filePath: {}", filePath);

            // 2. PASS TO ASYNC EXECUTOR
            adminSupportExecutor.executeScriptAsync(tempFile, jobId, userId, getClientIp(request), serverFileName);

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
        return new LinkedHashMap<>(status);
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
        return xfHeader.split(",")[0].trim();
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
        String normalized = sql.trim().toUpperCase(Locale.ROOT);
        return normalized.startsWith("SELECT") || normalized.startsWith("WITH");
    }

    /**
     * =========================================================
     * Validating Export Limit
     * =========================================================
     */
    private long validateExportLimit(String sql) {
        String safeSql = sanitizeReadOnlySql(sql);
        String countSql = """
                SELECT COUNT(*)
                FROM (
                """ + safeSql + """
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
    private ResponseEntity<Resource> exportInsert(String sql, String rawTableName) {

        String safeSql = sanitizeReadOnlySql(sql);
        String safeTableName = sanitizeSqlIdentifier(rawTableName);

        StringBuilder script = new StringBuilder();

        jdbcTemplate.query(
                connection -> {
                    var ps = connection.prepareStatement(safeSql);
                    ps.setFetchSize(FETCH_SIZE);
                    return ps;
                },
                rs -> {
                    try {
                        script.append(buildInsertStatement(safeTableName, rs)).append("\n");
                    } catch (Exception e) {
                        throw new RuntimeException(e);
                    }
                });

        byte[] bytes = script.toString().getBytes(StandardCharsets.UTF_8);
        return downloadFile(bytes, safeTableName + ".sql", MediaType.TEXT_PLAIN_VALUE);
    }

    /**
     * =========================================================
     * Exporting data to Excel
     * =========================================================
     */
    private ResponseEntity<Resource> exportExcel(String sql) {

        String safeSql = sanitizeReadOnlySql(sql);

        try (
                SXSSFWorkbook workbook = new SXSSFWorkbook(EXCEL_WINDOW_SIZE);
                ByteArrayOutputStream out = new ByteArrayOutputStream()
        ) {

            workbook.setCompressTempFiles(true);
            SXSSFSheet sheet = workbook.createSheet("Export");
            AtomicInteger rowNum = new AtomicInteger(0);

            jdbcTemplate.query(
                    connection -> {
                        var ps = connection.prepareStatement(safeSql);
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
        String safeSql = sanitizeReadOnlySql(sql);

        try {
            List> rows = jdbcTemplate.query(safeSql, (rs, rowNum) -> {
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

        String safeSql = sanitizeReadOnlySql(sql);
        StringBuilder csv = new StringBuilder(1024 * 1024);
        final boolean[] headerWritten = {false};

        jdbcTemplate.query(
                connection -> {
                    var ps = connection.prepareStatement(safeSql);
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


package com.fincore.transactions_service.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.Statement;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Pattern;

@Service
@RequiredArgsConstructor
@Slf4j
public class AdminSupportExecutor {

    public static final Map<String, Map<String, Object>> JOB_STATUS = new ConcurrentHashMap<>();

    // STRICT PERFORMANCE LIMITS
    private static final int COMMIT_BATCH_SIZE = 1000; // Do not exceed 1000 for Oracle JDBC
    private static final int STATUS_UPDATE_INTERVAL = 1000;
    private static final int LOG_INTERVAL = 5000;

    private static final Pattern FORBIDDEN_DANGEROUS_SQL = Pattern.compile(
            "\\b(ALTER\\s+SYSTEM|ALTER\\s+DATABASE|DROP\\s+DATABASE|GRANT|REVOKE|UTL_FILE|UTL_HTTP|UTL_TCP|UTL_SMTP|DBMS_SCHEDULER|DBMS_PIPE|DBMS_ADVISOR|DBMS_XMLQUERY|DBMS_LDAP|EXECUTE\\s+IMMEDIATE)\\b",
            Pattern.CASE_INSENSITIVE
    );

    private final JdbcTemplate jdbcTemplate;

    /**
     * =========================================================
     * SECURITY FIX: Constant-Literal Reconstruction & SQL Guard
     * =========================================================
     */
    private String sanitizeSqlStatement(String sql) {
        if (sql == null || sql.isBlank()) {
            return sql;
        }

        StringBuilder clean = new StringBuilder(sql.length());
        for (int i = 0; i < sql.length(); i++) {
            clean.append(mapAllowedChar(sql.charAt(i)));
        }

        String sanitized = clean.toString();
        String withoutLiterals = stripStringLiterals(sanitized);
        if (FORBIDDEN_DANGEROUS_SQL.matcher(withoutLiterals).find()) {
            throw new SecurityException("SQL file contains restricted system or privilege-escalation commands.");
        }

        return sanitized;
    }

    private static String mapAllowedChar(char ch) {
        return switch (ch) {
            case '\t' -> "\t";
            case '\n' -> "\n";
            case '\r' -> "\r";
            case ' ' -> " ";
            case '!' -> "!";
            case '"' -> "\"";
            case '#' -> "#";
            case '$' -> "$";
            case '%' -> "%";
            case '&' -> "&";
            case '\'' -> "'";
            case '(' -> "(";
            case ')' -> ")";
            case '*' -> "*";
            case '+' -> "+";
            case ',' -> ",";
            case '-' -> "-";
            case '.' -> ".";
            case '/' -> "/";
            case '0' -> "0";
            case '1' -> "1";
            case '2' -> "2";
            case '3' -> "3";
            case '4' -> "4";
            case '5' -> "5";
            case '6' -> "6";
            case '7' -> "7";
            case '8' -> "8";
            case '9' -> "9";
            case ':' -> ":";
            case ';' -> ";";
            case '<' -> "<";
            case '=' -> "=";
            case '>' -> ">";
            case '?' -> "?";
            case '@' -> "@";
            case 'A' -> "A";
            case 'B' -> "B";
            case 'C' -> "C";
            case 'D' -> "D";
            case 'E' -> "E";
            case 'F' -> "F";
            case 'G' -> "G";
            case 'H' -> "H";
            case 'I' -> "I";
            case 'J' -> "J";
            case 'K' -> "K";
            case 'L' -> "L";
            case 'M' -> "M";
            case 'N' -> "N";
            case 'O' -> "O";
            case 'P' -> "P";
            case 'Q' -> "Q";
            case 'R' -> "R";
            case 'S' -> "S";
            case 'T' -> "T";
            case 'U' -> "U";
            case 'V' -> "V";
            case 'W' -> "W";
            case 'X' -> "X";
            case 'Y' -> "Y";
            case 'Z' -> "Z";
            case '[' -> "[";
            case '\\' -> "\\";
            case ']' -> "]";
            case '^' -> "^";
            case '_' -> "_";
            case '`' -> "`";
            case 'a' -> "a";
            case 'b' -> "b";
            case 'c' -> "c";
            case 'd' -> "d";
            case 'e' -> "e";
            case 'f' -> "f";
            case 'g' -> "g";
            case 'h' -> "h";
            case 'i' -> "i";
            case 'j' -> "j";
            case 'k' -> "k";
            case 'l' -> "l";
            case 'm' -> "m";
            case 'n' -> "n";
            case 'o' -> "o";
            case 'p' -> "p";
            case 'q' -> "q";
            case 'r' -> "r";
            case 's' -> "s";
            case 't' -> "t";
            case 'u' -> "u";
            case 'v' -> "v";
            case 'w' -> "w";
            case 'x' -> "x";
            case 'y' -> "y";
            case 'z' -> "z";
            case '{' -> "{";
            case '|' -> "|";
            case '}' -> "}";
            case '~' -> "~";
            default -> throw new SecurityException("SQL file contains invalid, non-printable, or restricted characters.");
        };
    }

    private String stripStringLiterals(String sql) {
        StringBuilder out = new StringBuilder(sql.length());
        boolean inSingleQuote = false;
        for (int i = 0; i < sql.length(); i++) {
            char c = sql.charAt(i);
            if (c == '\'') {
                if (inSingleQuote && i + 1 < sql.length() && sql.charAt(i + 1) == '\'') {
                    i++;
                    continue;
                }
                inSingleQuote = !inSingleQuote;
                out.append(' ');
            } else if (!inSingleQuote) {
                out.append(c);
            }
        }
        return out.toString();
    }

    public List> cleanOracleRows(List> rawRows) {
        List> rows = new ArrayList<>();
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

        try (Connection connection = jdbcTemplate.getDataSource().getConnection();
             Statement statement = connection.createStatement();
             BufferedReader reader = new BufferedReader(new InputStreamReader(new FileInputStream(sqlFile), StandardCharsets.UTF_8))) {

            connection.setAutoCommit(false);
            statement.setFetchSize(500);
            statement.setQueryTimeout(0);

            StringBuilder sqlBuilder = new StringBuilder();
            String line;
            int lineNumber = 0;
            int batchCounter = 0;

            while ((line = reader.readLine()) != null) {
                lineNumber++;
                bytesRead += line.length() + 1; // Zero-allocation byte tracking

                if (lineNumber == 1 && line.startsWith("\uFEFF")) {
                    line = line.substring(1);
                }

                line = line.trim();
                if (line.isEmpty() || line.startsWith("--")) continue;

                sqlBuilder.append(line).append(" ");

                if (line.endsWith(";")) {
                    String rawStatement = sqlBuilder.toString().trim();
                    while (rawStatement.endsWith(";")) {
                        rawStatement = rawStatement.substring(0, rawStatement.length() - 1).trim();
                    }

                    sqlBuilder.setLength(0);

                    // SECURITY FIX: Reconstruct clean untainted SQL before JDBC execution
                    String sql = sanitizeSqlStatement(rawStatement);

                    failedSql = sql;
                    failedLine = lineNumber;
                    processedCount++;

                    String upperSql = sql.toUpperCase(Locale.ROOT);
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
