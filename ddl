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
import org.springframework.jdbc.core.ResultSetExtractor;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.sql.PreparedStatement;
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
    private static final long MAX_EXPORT_LIMIT = 1_000_000L;
    private static final int MAX_PAGE = 1_000_000;
    private static final int MAX_PAGE_SIZE = 1000;
    private static final int MAX_LOG_LENGTH = 200;
    private static final String HDFS_BASE_DIR = "/admin-support";

    private static final Pattern UUID_PATTERN = Pattern.compile(
            "^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"
    );

    private static final Pattern FORBIDDEN_READ_ONLY_KEYWORDS = Pattern.compile(
            "\\b(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|CREATE|MERGE|GRANT|REVOKE|EXEC|EXECUTE|CALL|UTL_FILE|UTL_HTTP|UTL_TCP|UTL_SMTP|DBMS_SCHEDULER|DBMS_PIPE|DBMS_ADVISOR|DBMS_XMLQUERY|DBMS_LDAP)\\b",
            Pattern.CASE_INSENSITIVE
    );

    private static final Pattern FORBIDDEN_DANGEROUS_SQL = Pattern.compile(
            "\\b(ALTER\\s+SYSTEM|ALTER\\s+DATABASE|DROP\\s+DATABASE|GRANT|REVOKE|UTL_FILE|UTL_HTTP|UTL_TCP|UTL_SMTP|DBMS_SCHEDULER|DBMS_PIPE|DBMS_ADVISOR|DBMS_XMLQUERY|DBMS_LDAP|EXECUTE\\s+IMMEDIATE)\\b",
            Pattern.CASE_INSENSITIVE
    );

    // Oracle 12.2+ supports identifiers up to 128 characters
    private static final Pattern VALID_ORACLE_IDENTIFIER = Pattern.compile(
            "^[A-Za-z][A-Za-z0-9_$#]{0,127}(\\.[A-Za-z][A-Za-z0-9_$#]{0,127})?$"
    );

    private static final Pattern VALID_ORACLE_COLUMN = Pattern.compile(
            "^[A-Za-z][A-Za-z0-9_$#]{0,127}$"
    );

    private static final Pattern VALID_UPLOAD_FILENAME = Pattern.compile(
            "^[a-zA-Z0-9_.-]+$"
    );

    private final JdbcTemplate jdbcTemplate;
    private final AdminSupportExecutor adminSupportExecutor;
    private final FileSystem hdfsFileSystem;

    /**
     * =========================================================
     * INPUT & SQL VALIDATION HELPERS
     * =========================================================
     */
    private String validatePrintableAscii(String input, String fieldLabel) {
        if (input == null || input.isBlank()) {
            throw new IllegalArgumentException(fieldLabel + " cannot be empty");
        }
        for (int i = 0; i < input.length(); i++) {
            char ch = input.charAt(i);
            boolean allowed = ch == '\t' || ch == '\n' || ch == '\r' || (ch >= 0x20 && ch <= 0x7E);
            if (!allowed) {
                throw new SecurityException(fieldLabel + " contains invalid, non-printable, or non-ASCII characters.");
            }
        }
        return input;
    }

    private String sanitizeReadOnlySql(String sql) {
        String sanitized = validatePrintableAscii(sql, "SQL").trim();
        while (sanitized.endsWith(";")) {
            sanitized = sanitized.substring(0, sanitized.length() - 1).trim();
        }

        String withoutLiteralsOrComments = stripLiteralsAndComments(sanitized);
        String upper = withoutLiteralsOrComments.trim().toUpperCase(Locale.ROOT);
        if (!upper.startsWith("SELECT") && !upper.startsWith("WITH")) {
            throw new SecurityException("Only SELECT or WITH read-only queries are permitted.");
        }
        if (withoutLiteralsOrComments.contains(";")) {
            throw new SecurityException("Multiple statements are not permitted in a read-only query.");
        }
        if (FORBIDDEN_READ_ONLY_KEYWORDS.matcher(withoutLiteralsOrComments).find()) {
            throw new SecurityException("Read-only query contains restricted DML, DDL, or system keywords.");
        }

        return sanitized;
    }

    private String sanitizeAdminStatement(String sql) {
        String sanitized = validatePrintableAscii(sql, "SQL").trim();
        String withoutLiteralsOrComments = stripLiteralsAndComments(sanitized);

        if (FORBIDDEN_DANGEROUS_SQL.matcher(withoutLiteralsOrComments).find()) {
            throw new SecurityException("SQL contains restricted system or privilege-escalation commands.");
        }

        return sanitized;
    }

    private String sanitizeSqlIdentifier(String identifier) {
        String sanitized = validatePrintableAscii(identifier, "Table name").trim();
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
        String sanitized = validatePrintableAscii(originalFilename, "Filename").trim();
        if (!VALID_UPLOAD_FILENAME.matcher(sanitized).matches()
                || !sanitized.toLowerCase(Locale.ROOT).endsWith(".sql")) {
            throw new SecurityException(
                    "Filename must be a valid .sql file containing only alphanumeric, underscore, dot, or hyphen characters."
            );
        }
        return sanitized;
    }

    private String sanitizeForLog(String value) {
        if (value == null) {
            return "null";
        }
        String sanitized = value.replaceAll("[\\r\\n\\t\\p{Cntrl}]", "_");
        return sanitized.length() > MAX_LOG_LENGTH
                ? sanitized.substring(0, MAX_LOG_LENGTH) + "..."
                : sanitized;
    }

    private static boolean isNotWordChar(char c) {
        return !(Character.isLetterOrDigit(c) || c == '_' || c == '$' || c == '#');
    }

    /**
     * Strips single-quoted literals (including Oracle q'[...]' quoting),
     * -- line comments, and block comments so keyword checks cannot be bypassed
     * and legitimate string literals do not trigger false positives.
     */
    private String stripLiteralsAndComments(String sql) {
        StringBuilder out = new StringBuilder(sql.length());
        int len = sql.length();
        int i = 0;

        while (i < len) {
            char c = sql.charAt(i);
            char next = (i + 1 < len) ? sql.charAt(i + 1) : '\0';

            // Single-line comment
            if (c == '-' && next == '-') {
                i += 2;
                while (i < len && sql.charAt(i) != '\n' && sql.charAt(i) != '\r') {
                    i++;
                }
                out.append(' ');
                continue;
            }

            // Block comment
            if (c == '/' && next == '*') {
                int close = sql.indexOf("*/", i + 2);
                if (close < 0) {
                    throw new SecurityException("Malformed SQL: unclosed block comment.");
                }
                i = close + 2;
                out.append(' ');
                continue;
            }

            // Oracle alternative quoting: q'[...]', nq'[...]', etc.
            boolean isAltQuote = (c == 'q' || c == 'Q')
                    && next == '\''
                    && i + 2 < len
                    && (i == 0
                    || isNotWordChar(sql.charAt(i - 1))
                    || ((sql.charAt(i - 1) == 'n' || sql.charAt(i - 1) == 'N')
                    && (i == 1 || isNotWordChar(sql.charAt(i - 2)))));
            if (isAltQuote) {
                char openDelim = sql.charAt(i + 2);
                char closeDelim = switch (openDelim) {
                    case '[' -> ']';
                    case '{' -> '}';
                    case '(' -> ')';
                    case '<' -> '>';
                    default -> openDelim;
                };
                int close = sql.indexOf(closeDelim + "'", i + 3);
                if (close < 0) {
                    throw new SecurityException("Malformed SQL: unclosed Oracle alternative-quoted literal.");
                }
                i = close + 2;
                out.append(' ');
                continue;
            }

            // Standard single-quoted string literal
            if (c == '\'') {
                i++;
                boolean closed = false;
                while (i < len) {
                    if (sql.charAt(i) == '\'') {
                        if (i + 1 < len && sql.charAt(i + 1) == '\'') {
                            i += 2;
                            continue;
                        }
                        i++;
                        closed = true;
                        break;
                    }
                    i++;
                }
                if (!closed) {
                    throw new SecurityException("Malformed SQL: unclosed string literal.");
                }
                out.append(' ');
                continue;
            }

            out.append(c);
            i++;
        }

        return out.toString();
    }

    /**
     * Splits a standard SQL block on semicolons while ignoring semicolons inside
     * string literals (including Oracle q'[...]') and SQL comments.
     */
    private List<String> splitStandardSql(String block) {
        List<String> parts = new ArrayList<>();
        int len = block.length();
        int start = 0;
        int i = 0;

        while (i < len) {
            char c = block.charAt(i);
            char next = (i + 1 < len) ? block.charAt(i + 1) : '\0';

            if (c == '-' && next == '-') {
                i += 2;
                while (i < len && block.charAt(i) != '\n' && block.charAt(i) != '\r') {
                    i++;
                }
                continue;
            }

            if (c == '/' && next == '*') {
                int close = block.indexOf("*/", i + 2);
                if (close < 0) {
                    throw new SecurityException("Malformed SQL: unclosed block comment.");
                }
                i = close + 2;
                continue;
            }

            boolean isAltQuote = (c == 'q' || c == 'Q')
                    && next == '\''
                    && i + 2 < len
                    && (i == 0
                    || isNotWordChar(block.charAt(i - 1))
                    || ((block.charAt(i - 1) == 'n' || block.charAt(i - 1) == 'N')
                    && (i == 1 || isNotWordChar(block.charAt(i - 2)))));
            if (isAltQuote) {
                char openDelim = block.charAt(i + 2);
                char closeDelim = switch (openDelim) {
                    case '[' -> ']';
                    case '{' -> '}';
                    case '(' -> ')';
                    case '<' -> '>';
                    default -> openDelim;
                };
                int close = block.indexOf(closeDelim + "'", i + 3);
                if (close < 0) {
                    throw new SecurityException("Malformed SQL: unclosed Oracle alternative-quoted literal.");
                }
                i = close + 2;
                continue;
            }

            if (c == '\'') {
                i++;
                boolean closed = false;
                while (i < len) {
                    if (block.charAt(i) == '\'') {
                        if (i + 1 < len && block.charAt(i + 1) == '\'') {
                            i += 2;
                            continue;
                        }
                        i++;
                        closed = true;
                        break;
                    }
                    i++;
                }
                if (!closed) {
                    throw new SecurityException("Malformed SQL: unclosed string literal.");
                }
                continue;
            }

            if (c == ';') {
                parts.add(block.substring(start, i));
                start = i + 1;
            }

            i++;
        }

        if (start < len) {
            parts.add(block.substring(start));
        }

        return parts;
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

        if (jdbcType == java.sql.Types.CLOB
                || jdbcType == java.sql.Types.NCLOB
                || "CLOB".equalsIgnoreCase(typeName)
                || "NCLOB".equalsIgnoreCase(typeName)) {
            return rs.getString(index);
        }

        if (jdbcType == java.sql.Types.LONGVARCHAR
                || jdbcType == java.sql.Types.LONGNVARCHAR) {
            return rs.getString(index);
        }

        Object value = rs.getObject(index);
        if (value == null) {
            return null;
        }

        if (value instanceof java.sql.Clob clob) {
            return clob.getSubString(1, (int) Math.min(clob.length(), Integer.MAX_VALUE));
        }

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
        String rawSql = "";
        Map<String, Object> response = new HashMap<>();

        try {
            rawSql = dto.getSql() == null ? "" : validatePrintableAscii(dto.getSql().trim(), "SQL");

            log.info(
                    "ADMIN SQL EXECUTION STARTED | userId={} | clientIp={} | page={} | size={}",
                    sanitizeForLog(userId),
                    sanitizeForLog(clientIp),
                    dto.getPage(),
                    dto.getSize()
            );

            List<String> cleanStatements = parseSqlStatements(rawSql);
            if (cleanStatements.isEmpty()) {
                log.warn("Execution aborted: No valid SQL statements found after parsing and filtering.");
                response.put("error", true);
                response.put("message", "SQL cannot be empty or consist only of ignored commands.");
                return response;
            }

            boolean isSingleSelect = cleanStatements.size() == 1 && isSelectQuery(cleanStatements.get(0));
            int page = dto.getPage() != null ? dto.getPage() : 0;
            int size = dto.getSize() != null ? dto.getSize() : 10;

            if (page < 0 || page > MAX_PAGE || size <= 0 || size > MAX_PAGE_SIZE) {
                throw new IllegalArgumentException(
                        "Invalid pagination parameters: page must be between 0 and " + MAX_PAGE
                                + " and size between 1 and " + MAX_PAGE_SIZE + "."
                );
            }

            if (isSingleSelect) {
                String executableSelect = sanitizeReadOnlySql(cleanStatements.get(0));
                log.info("Executing SINGLE SELECT statement. Pagination applied (Page: {}, Size: {})", page, size);

                String countSql = "SELECT COUNT(*) FROM (\n" + executableSelect + "\n) CNT";
                Integer total = jdbcTemplate.queryForObject(countSql, Integer.class);
                if (total == null) {
                    total = 0;
                }
                log.info("Total rows found for SELECT query: {}", total);

                long startRow = (long) page * size;
                String paginatedSql = executableSelect + "\nOFFSET ? ROWS FETCH NEXT ? ROWS ONLY";

                List<Object> columns = new ArrayList<>();
                List<AdminSupportExecutor.RowData> rawRows = new ArrayList<>();

                jdbcTemplate.query(paginatedSql, (ResultSetExtractor<Void>) rs -> {
                    ResultSetMetaData metaData = rs.getMetaData();
                    int columnCount = metaData.getColumnCount();

                    if (columns.isEmpty()) {
                        for (int i = 1; i <= columnCount; i++) {
                            columns.add(Map.of("name", metaData.getColumnLabel(i)));
                        }
                    }

                    while (rs.next()) {
                        AdminSupportExecutor.RowData row = new AdminSupportExecutor.RowData();
                        for (int i = 1; i <= columnCount; i++) {
                            row.put(metaData.getColumnLabel(i), getSafeValue(rs, i));
                        }
                        rawRows.add(row);
                    }
                    return null;
                }, startRow, size);

                List<AdminSupportExecutor.RowData> rows = adminSupportExecutor.cleanOracleRows(rawRows);

                response.put("error", false);
                response.put("columns", columns);
                response.put("rows", rows);
                response.put("total", total);
                response.put("page", page);
                response.put("size", size);

                adminSupportExecutor.insertExecutionLog(
                        UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "SUCCESS",
                        1, 1, 1, 0, 0, 0, 1, null, null, null, null,
                        1, Duration.between(start, Instant.now()).toSeconds(), rawSql
                );

                log.info("SINGLE SELECT executed successfully. Returning {} rows to UI.", rows.size());
                return response;
            }

            int successCount = 0;
            int insertCount = 0;
            int updateCount = 0;
            int deleteCount = 0;
            int otherCount = 0;

            log.info("Executing {} DML/DDL/PLSQL statement(s) sequentially...", cleanStatements.size());

            for (int i = 0; i < cleanStatements.size(); i++) {
                String sql = sanitizeAdminStatement(cleanStatements.get(i));
                log.info("Executing Statement {}/{} (length={})", (i + 1), cleanStatements.size(), sql.length());

                try {
                    jdbcTemplate.execute(sql);
                    successCount++;

                    String upperSql = stripLiteralsAndComments(sql).trim().toUpperCase(Locale.ROOT);
                    if (upperSql.startsWith("INSERT")) {
                        insertCount++;
                    } else if (upperSql.startsWith("UPDATE")) {
                        updateCount++;
                    } else if (upperSql.startsWith("DELETE")) {
                        deleteCount++;
                    } else {
                        otherCount++;
                    }

                    log.info("Statement {}/{} executed successfully.", (i + 1), cleanStatements.size());
                } catch (Exception e) {
                    Throwable rootCause = getRootCause(e);
                    log.error(
                            "Execution failed at Statement {}/{}. Root Cause: {}",
                            (i + 1),
                            cleanStatements.size(),
                            sanitizeForLog(rootCause.getMessage())
                    );

                    adminSupportExecutor.insertExecutionLog(
                            UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "FAILED",
                            cleanStatements.size(), successCount, successCount,
                            insertCount, updateCount, deleteCount, otherCount,
                            i + 1, sql, rootCause.getClass().getSimpleName(), rootCause.getMessage(),
                            0, Duration.between(start, Instant.now()).toSeconds(), rawSql
                    );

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

            adminSupportExecutor.insertExecutionLog(
                    UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "SUCCESS",
                    successCount, successCount, successCount,
                    insertCount, updateCount, deleteCount, otherCount,
                    null, null, null, null,
                    successCount, Duration.between(start, Instant.now()).toSeconds(), rawSql
            );

            log.info("ALL DML/DDL/PLSQL statements executed successfully. Total Executed: {}", successCount);
            return response;

        } catch (Exception e) {
            Throwable rootCause = getRootCause(e);
            log.error("ADMIN SQL EXECUTION FAILED. Root Cause: {}", sanitizeForLog(rootCause.getMessage()));

            adminSupportExecutor.insertExecutionLog(
                    UUID.randomUUID().toString(), userId, clientIp, null, "COMMAND", "FAILED",
                    0, 0, 0, 0, 0, 0, 0,
                    null, rawSql, rootCause.getClass().getSimpleName(), rootCause.getMessage(),
                    0, Duration.between(start, Instant.now()).toSeconds(), rawSql
            );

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

        String[] blocks = rawSql.split("(?m)^\\s*/\\s*$");
        log.info("Split raw SQL into {} block(s) using PL/SQL terminator '/'", blocks.length);

        for (int i = 0; i < blocks.length; i++) {
            String block = blocks[i].trim();
            if (block.isEmpty()) {
                continue;
            }

            if (isPlSqlBlock(block)) {
                log.info("Block {} identified as PL/SQL block. Keeping intact.", i + 1);
                statements.add(block);
            } else {
                List<String> sqlStmts = splitStandardSql(block);
                log.info("Block {} identified as standard SQL. Split yielded {} potential statement(s).", i + 1, sqlStmts.size());

                for (String stmt : sqlStmts) {
                    String clean = stmt.replaceAll("(?m)^\\s*--.*", "").trim();
                    if (clean.isEmpty()) {
                        continue;
                    }
                    if (isIgnoredCommand(clean)) {
                        log.info("SECURITY/FILTER: Ignoring restricted or client command.");
                        continue;
                    }
                    statements.add(clean);
                }
            }
        }

        log.info("Parsing complete. {} executable statement(s) successfully identified.", statements.size());
        return statements;
    }

    private boolean isIgnoredCommand(String sql) {
        String upper = sql.trim().toUpperCase(Locale.ROOT);
        if (upper.startsWith("COMMIT") || upper.startsWith("ROLLBACK")) {
            return true;
        }
        return upper.startsWith("SET ")
                || upper.startsWith("SHOW ")
                || upper.startsWith("SPOOL ")
                || upper.startsWith("PROMPT ")
                || upper.equals("EXIT")
                || upper.equals("QUIT")
                || upper.equals("/");
    }

    private boolean isPlSqlBlock(String sql) {
        String normalized = stripLiteralsAndComments(sql).trim().toUpperCase(Locale.ROOT);
        if (normalized.startsWith("DECLARE") || normalized.startsWith("BEGIN")) {
            return true;
        }
        return normalized.matches(
                "(?s)^CREATE\\s+(OR\\s+REPLACE\\s+)?(EDITIONABLE\\s+|NONEDITIONABLE\\s+)?(PROCEDURE|FUNCTION|TRIGGER|PACKAGE|TYPE).*"
        );
    }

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
        String rawSql = dto.getSql() == null ? "" : validatePrintableAscii(dto.getSql().trim(), "SQL");

        List<String> cleanStatements = parseSqlStatements(rawSql);
        if (cleanStatements.size() != 1) {
            throw new IllegalArgumentException("Export requires exactly one valid SELECT statement.");
        }

        String sql = sanitizeReadOnlySql(cleanStatements.get(0));
        dto.setSql(sql);

        long count = validateExportLimit(sql);

        String exportType = dto.getExportType() == null
                ? "CSV"
                : dto.getExportType().trim().toUpperCase(Locale.ROOT);

        log.info(
                "EXPORT STARTED | user={} | type={} | rows={}",
                sanitizeForLog(userId),
                sanitizeForLog(exportType),
                count
        );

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
        File tempFile = null;
        boolean handoffToAsync = false;

        try {
            if (file == null || file.isEmpty()) {
                throw new IllegalArgumentException("Uploaded SQL file cannot be empty.");
            }

            // Original filename is validated solely for audit logging and never used in file paths
            String validatedOriginalName = sanitizeFileNameForLog(file.getOriginalFilename());

            // Strictly server-generated UUID filename for temp file and HDFS path
            String jobId = UUID.randomUUID().toString();
            String serverFileName = "admin_script_" + jobId + ".sql";

            log.info(
                    "Receiving SQL Script: {} (stored as {})",
                    sanitizeForLog(validatedOriginalName),
                    serverFileName
            );

            tempFile = Files.createTempFile("admin_script_", ".sql").toFile();
            Path filePath = new Path(basePath, serverFileName);

            String resolvedPath = filePath.toUri().getPath();
            if (resolvedPath == null
                    || !resolvedPath.startsWith(HDFS_BASE_DIR + "/")
                    || resolvedPath.contains("..")) {
                throw new SecurityException("Resolved HDFS path escapes base directory.");
            }

            file.transferTo(tempFile);

            boolean backupSucceeded = false;
            try {
                if (!hdfsFileSystem.exists(basePath)) {
                    hdfsFileSystem.mkdirs(basePath);
                }
                try (InputStream in = new FileInputStream(tempFile);
                     FSDataOutputStream out = hdfsFileSystem.create(filePath)) {
                    IOUtils.copyBytes(in, out, 4096, true);
                }
                backupSucceeded = true;
            } catch (Exception hdfsEx) {
                log.error("HDFS Backup failed, proceeding with execution: {}", sanitizeForLog(hdfsEx.getMessage()));
            }

            if (backupSucceeded) {
                log.info("HDFS Backup succeeded | fileName={} | filePath={}", serverFileName, filePath);
            }

            adminSupportExecutor.executeScriptAsync(tempFile, jobId, userId, getClientIp(request), serverFileName);
            handoffToAsync = true;

            response.put("jobId", jobId);
            response.put("status", "STARTED");
            return response;

        } catch (Exception e) {
            log.error("Failed to initialize script upload process: {}", sanitizeForLog(e.getMessage()));
            response.put("error", true);
            response.put("message", e.getMessage());
            return response;
        } finally {
            if (!handoffToAsync && tempFile != null) {
                try {
                    Files.deleteIfExists(tempFile.toPath());
                } catch (Exception cleanupEx) {
                    log.error("FAILED TO CLEAN UP TEMP FILE: {}", sanitizeForLog(cleanupEx.getMessage()));
                }
            }
        }
    }

    /**
     * =========================================================
     * GET LIVE JOB STATUS
     * =========================================================
     */
    @Override
    public Map<String, Object> getJobStatus(String jobId) {
        if (jobId == null || !UUID_PATTERN.matcher(jobId).matches()) {
            return Map.of("status", "NOT_FOUND");
        }
        Map<String, Object> status = AdminSupportExecutor.JOB_STATUS.get(jobId);
        if (status == null) {
            return Map.of("status", "NOT_FOUND");
        }
        return new LinkedHashMap<>(status);
    }

    private String getClientIp(HttpServletRequest request) {
        String xfHeader = request.getHeader("X-Forwarded-For");
        if (xfHeader == null || xfHeader.isBlank() || "unknown".equalsIgnoreCase(xfHeader)) {
            return request.getRemoteAddr();
        }
        return xfHeader.split(",")[0].trim();
    }

    private boolean isSelectQuery(String sql) {
        if (sql == null || sql.isBlank()) {
            return false;
        }
        String normalized = stripLiteralsAndComments(sql).trim().toUpperCase(Locale.ROOT);
        return normalized.startsWith("SELECT") || normalized.startsWith("WITH");
    }

    private long validateExportLimit(String sql) {
        String safeSql = sanitizeReadOnlySql(sql);
        String countSql = "SELECT COUNT(*) FROM (\n" + safeSql + "\n) CNT";
        Long count = jdbcTemplate.queryForObject(countSql, Long.class);

        if (count == null) {
            count = 0L;
        }
        if (count > MAX_EXPORT_LIMIT) {
            throw new IllegalStateException("Export limit exceeded. Maximum " + MAX_EXPORT_LIMIT + " rows allowed.");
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
            if (!VALID_ORACLE_COLUMN.matcher(column).matches()) {
                throw new SecurityException("Invalid column name for INSERT export: " + column);
            }
            String columnType = meta.getColumnTypeName(i);

            Object value = getSafeValue(rs, i);
            columns.append(column);

            if (value == null) {
                values.append("NULL");
            } else if (columnType.equalsIgnoreCase("NUMBER")
                    || columnType.equalsIgnoreCase("INTEGER")
                    || columnType.equalsIgnoreCase("FLOAT")
                    || columnType.equalsIgnoreCase("BINARY_FLOAT")
                    || columnType.equalsIgnoreCase("BINARY_DOUBLE")) {
                values.append(value);
            } else if (columnType.toUpperCase(Locale.ROOT).contains("TIMESTAMP")) {
                Timestamp ts = rs.getTimestamp(i);
                if (ts == null) {
                    values.append("NULL");
                } else {
                    String formatted = ts.toLocalDateTime().format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"));
                    values.append("TO_TIMESTAMP('").append(formatted).append("','YYYY-MM-DD HH24:MI:SS')");
                }
            } else if ("DATE".equalsIgnoreCase(columnType)) {
                java.sql.Date date = rs.getDate(i);
                if (date == null) {
                    values.append("NULL");
                } else {
                    values.append("TO_DATE('").append(date).append("','YYYY-MM-DD')");
                }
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
                    PreparedStatement ps = connection.prepareStatement(safeSql);
                    ps.setFetchSize(FETCH_SIZE);
                    return ps;
                },
                rs -> {
                    try {
                        script.append(buildInsertStatement(safeTableName, rs)).append("\n");
                    } catch (Exception e) {
                        throw new RuntimeException(e);
                    }
                }
        );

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
        SXSSFWorkbook workbook = new SXSSFWorkbook(EXCEL_WINDOW_SIZE);

        try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            workbook.setCompressTempFiles(true);
            SXSSFSheet sheet = workbook.createSheet("Export");
            AtomicInteger rowNum = new AtomicInteger(0);

            jdbcTemplate.query(
                    connection -> {
                        PreparedStatement ps = connection.prepareStatement(safeSql);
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
                    }
            );

            workbook.write(out);
            return downloadFile(
                    out.toByteArray(),
                    "export.xlsx",
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            );
        } catch (Exception e) {
            throw new RuntimeException("Excel export failed", e);
        } finally {
            workbook.dispose();
            try {
                workbook.close();
            } catch (Exception closeEx) {
                log.warn("Failed to close SXSSFWorkbook: {}", sanitizeForLog(closeEx.getMessage()));
            }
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
            List<AdminSupportExecutor.RowData> rows = jdbcTemplate.query(safeSql, (rs, rowNum) -> {
                ResultSetMetaData meta = rs.getMetaData();
                int cols = meta.getColumnCount();
                AdminSupportExecutor.RowData map = new AdminSupportExecutor.RowData();
                for (int i = 1; i <= cols; i++) {
                    map.put(meta.getColumnLabel(i), getSafeValue(rs, i));
                }
                return map;
            });

            ObjectMapper mapper = new ObjectMapper();
            byte[] bytes = mapper.writerWithDefaultPrettyPrinter().writeValueAsBytes(rows);
            return downloadFile(bytes, "export.json", MediaType.APPLICATION_JSON_VALUE);
        } catch (Exception e) {
            throw new RuntimeException("JSON export failed", e);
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
                    PreparedStatement ps = connection.prepareStatement(safeSql);
                    ps.setFetchSize(FETCH_SIZE);
                    return ps;
                },
                rs -> {
                    try {
                        ResultSetMetaData meta = rs.getMetaData();
                        int cols = meta.getColumnCount();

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
                }
        );

        return downloadFile(csv.toString().getBytes(StandardCharsets.UTF_8), "export.csv", "text/csv");
    }

    private String csvEscape(Object value) {
        if (value == null) {
            return "";
        }
        String text = value.toString();
        if (text.contains(",") || text.contains("\"") || text.contains("\n") || text.contains("\r")) {
            text = text.replace("\"", "\"\"");
            return "\"" + text + "\"";
        }
        return text;
    }

    private ResponseEntity<Resource> downloadFile(byte[] data, String fileName, String contentType) {
        String safeFileName = fileName.replaceAll("[\\r\\n\"\\\\/]", "_");
        ByteArrayResource resource = new ByteArrayResource(data);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + safeFileName + "\"")
                .contentLength(data.length)
                .contentType(MediaType.parseMediaType(contentType))
                .body(resource);
    }
}