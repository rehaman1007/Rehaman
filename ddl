package com.fincore.transactions_service.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import javax.sql.DataSource;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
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

    public static class RowData extends LinkedHashMap<String, Object> {
        private static final long serialVersionUID = 1L;
    }

    public static final Map<String, Map<String, Object>> JOB_STATUS = new ConcurrentHashMap<>();

    // STRICT PERFORMANCE LIMITS
    private static final int COMMIT_BATCH_SIZE = 1000; // Do not exceed 1000 for Oracle JDBC
    private static final int STATUS_UPDATE_INTERVAL = 1000;
    private static final int LOG_INTERVAL = 5000;
    private static final int MAX_LOG_LENGTH = 200;

    private static final Pattern FORBIDDEN_DANGEROUS_SQL = Pattern.compile(
            "\\b(ALTER\\s+SYSTEM|ALTER\\s+DATABASE|DROP\\s+DATABASE|GRANT|REVOKE|UTL_FILE|UTL_HTTP|UTL_TCP|UTL_SMTP|DBMS_SCHEDULER|DBMS_PIPE|DBMS_ADVISOR|DBMS_XMLQUERY|DBMS_LDAP|EXECUTE\\s+IMMEDIATE)\\b",
            Pattern.CASE_INSENSITIVE
    );

    private final JdbcTemplate jdbcTemplate;

    /**
     * =========================================================
     * SQL VALIDATION HELPERS
     * =========================================================
     */
    private String sanitizeSqlStatement(String sql) {
        if (sql == null || sql.isBlank()) {
            return sql;
        }
        for (int i = 0; i < sql.length(); i++) {
            char ch = sql.charAt(i);
            boolean allowed = ch == '\t' || ch == '\n' || ch == '\r' || (ch >= 0x20 && ch <= 0x7E);
            if (!allowed) {
                throw new SecurityException("SQL file contains invalid, non-printable, or non-ASCII characters.");
            }
        }

        String withoutLiteralsOrComments = stripLiteralsAndComments(sql);
        if (FORBIDDEN_DANGEROUS_SQL.matcher(withoutLiteralsOrComments).find()) {
            throw new SecurityException("SQL file contains restricted system or privilege-escalation commands.");
        }

        return sql;
    }

    private static boolean isNotWordChar(char c) {
        return !(Character.isLetterOrDigit(c) || c == '_' || c == '$' || c == '#');
    }

    private String stripLiteralsAndComments(String sql) {
        StringBuilder out = new StringBuilder(sql.length());
        int len = sql.length();
        int i = 0;

        while (i < len) {
            char c = sql.charAt(i);
            char next = (i + 1 < len) ? sql.charAt(i + 1) : '\0';

            if (c == '-' && next == '-') {
                i += 2;
                while (i < len && sql.charAt(i) != '\n' && sql.charAt(i) != '\r') {
                    i++;
                }
                out.append(' ');
                continue;
            }

            if (c == '/' && next == '*') {
                int close = sql.indexOf("*/", i + 2);
                if (close < 0) {
                    throw new SecurityException("Malformed SQL: unclosed block comment.");
                }
                i = close + 2;
                out.append(' ');
                continue;
            }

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

    private String sanitizeForLog(String value) {
        if (value == null) {
            return "null";
        }
        String sanitized = value.replaceAll("[\\r\\n\\t\\p{Cntrl}]", "_");
        return sanitized.length() > MAX_LOG_LENGTH
                ? sanitized.substring(0, MAX_LOG_LENGTH) + "..."
                : sanitized;
    }

    public List<RowData> cleanOracleRows(List<RowData> rawRows) {
        List<RowData> rows = new ArrayList<>();
        for (RowData rawRow : rawRows) {
            RowData cleanRow = new RowData();
            for (Map.Entry<String, Object> entry : rawRow.entrySet()) {
                Object value = entry.getValue();
                try {
                    if (value instanceof oracle.sql.TIMESTAMP ts) {
                        cleanRow.put(entry.getKey(), ts.timestampValue().toString());
                    } else if (value instanceof java.sql.Timestamp ts) {
                        cleanRow.put(entry.getKey(), ts.toLocalDateTime().toString());
                    } else if (value instanceof java.sql.Clob clob) {
                        cleanRow.put(entry.getKey(), clob.getSubString(1, (int) Math.min(clob.length(), Integer.MAX_VALUE)));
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

    public void insertExecutionLog(
            String jobId, String userId, String clientIp, String fileName,
            String executionType, String status, long totalStatements,
            int processedCount, int executedCount, int insertCount,
            int updateCount, int deleteCount, int otherCount,
            Integer failedStatementNumber, String failedSql, String exceptionType,
            String exceptionMessage, long executionSpeed, long elapsedSeconds, String sqlText) {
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
                        ?, ?, ?, ?, ?,
                        ?, ?, ?, ?, ?,
                        ?, ?, ?, ?, ?,
                        ?, ?, ?, ?,
                        SYSTIMESTAMP
                    )
                    """,
                    jobId, userId, clientIp, fileName, executionType,
                    status, totalStatements, executedCount, insertCount, updateCount,
                    deleteCount, otherCount, failedStatementNumber, failedSql, exceptionType,
                    exceptionMessage, executionSpeed, elapsedSeconds, sqlText
            );
        } catch (Exception e) {
            log.error("FAILED TO INSERT LOG: {}", sanitizeForLog(e.getMessage()));
        }
    }

    /**
     * CENTRALIZED STATUS UPDATER
     */
    private void updateJobStatus(
            String jobId, Instant start, long totalBytes, long bytesRead,
            int processedCount, int executedCount, int insertCount,
            int updateCount, int deleteCount, int otherCount,
            int lineNumber, String message) {
        Map<String, Object> statusMap = JOB_STATUS.computeIfAbsent(jobId, k -> new ConcurrentHashMap<>());

        int progress = totalBytes == 0 ? 0 : (int) ((bytesRead * 100) / totalBytes);
        long estimatedTotalStatements = bytesRead == 0 ? 0 : (totalBytes * processedCount) / bytesRead;
        long pendingStatements = Math.max(0, estimatedTotalStatements - executedCount);

        long elapsedMillis = Duration.between(start, Instant.now()).toMillis();
        long elapsedSeconds = Math.max(elapsedMillis / 1000, 1);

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
    }

    @Async("sqlTaskExecutor")
    public void executeScriptAsync(File sqlFile, String jobId, String userId, String clientIp, String hdfsFilename) {
        Instant start = Instant.now();
        log.info("Starting processing for file: {} | jobId={}", sanitizeForLog(hdfsFilename), sanitizeForLog(jobId));

        long startedAt = System.currentTimeMillis();
        long totalBytes = sqlFile == null ? 0L : sqlFile.length();
        long bytesRead = 0L;

        int processedCount = 0;
        int executedCount = 0;
        int insertCount = 0;
        int updateCount = 0;
        int deleteCount = 0;
        int otherCount = 0;
        int failedLine = 0;
        String failedSql = null;

        Map<String, Object> initMap = new ConcurrentHashMap<>();
        initMap.put("jobId", jobId);
        initMap.put("status", "RUNNING");
        initMap.put("startedAt", startedAt);
        JOB_STATUS.put(jobId, initMap);

        try {
            if (sqlFile == null || !sqlFile.isFile()) {
                throw new IllegalArgumentException("SQL script file is missing or unreadable.");
            }
            DataSource dataSource = jdbcTemplate.getDataSource();
            if (dataSource == null) {
                throw new IllegalStateException("DataSource is not configured.");
            }

            try (Connection connection = dataSource.getConnection();
                 Statement statement = connection.createStatement();
                 BufferedReader reader = new BufferedReader(
                         new InputStreamReader(new FileInputStream(sqlFile), StandardCharsets.UTF_8))) {

                connection.setAutoCommit(false);
                try {
                    statement.setFetchSize(500);
                    statement.setQueryTimeout(0);

                    StringBuilder sqlBuilder = new StringBuilder();
                    String line;
                    int lineNumber = 0;
                    int batchCounter = 0;

                    while ((line = reader.readLine()) != null) {
                        lineNumber++;
                        bytesRead += line.length() + 1L;

                        if (lineNumber == 1 && line.startsWith("\uFEFF")) {
                            line = line.substring(1);
                        }

                        line = line.trim();
                        if (line.isEmpty() || line.startsWith("--")) {
                            continue;
                        }

                        sqlBuilder.append(line).append(" ");

                        if (line.endsWith(";")) {
                            String rawStatement = sqlBuilder.toString().trim();
                            while (rawStatement.endsWith(";")) {
                                rawStatement = rawStatement.substring(0, rawStatement.length() - 1).trim();
                            }
                            sqlBuilder.setLength(0);

                            if (rawStatement.isEmpty()) {
                                continue;
                            }

                            String sql = sanitizeSqlStatement(rawStatement);
                            failedSql = sql;
                            failedLine = lineNumber;
                            processedCount++;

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

                            boolean isDDL = upperSql.startsWith("CREATE")
                                    || upperSql.startsWith("ALTER")
                                    || upperSql.startsWith("DROP")
                                    || upperSql.startsWith("TRUNCATE");

                            if (isDDL) {
                                if (batchCounter > 0) {
                                    int[] result = statement.executeBatch();
                                    connection.commit();
                                    statement.clearBatch();
                                    executedCount += result.length;
                                    batchCounter = 0;
                                    updateJobStatus(
                                            jobId, start, totalBytes, bytesRead,
                                            processedCount, executedCount, insertCount, updateCount,
                                            deleteCount, otherCount, lineNumber, "Flushed batch before DDL"
                                    );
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
                                    updateJobStatus(
                                            jobId, start, totalBytes, bytesRead,
                                            processedCount, executedCount, insertCount, updateCount,
                                            deleteCount, otherCount, lineNumber, "Executing DB Batch..."
                                    );
                                }
                            }

                            if (processedCount % STATUS_UPDATE_INTERVAL == 0) {
                                updateJobStatus(
                                        jobId, start, totalBytes, bytesRead,
                                        processedCount, executedCount, insertCount, updateCount,
                                        deleteCount, otherCount, lineNumber, "Parsing file into memory..."
                                );
                            }

                            if (processedCount % LOG_INTERVAL == 0) {
                                log.info("Job: {} -> Processed: {}, Executed: {}", sanitizeForLog(jobId), processedCount, executedCount);
                            }
                        }
                    }

                    if (batchCounter > 0) {
                        int[] result = statement.executeBatch();
                        connection.commit();
                        statement.clearBatch();
                        executedCount += result.length;
                    }
                } catch (Exception txEx) {
                    try {
                        connection.rollback();
                    } catch (Exception rollbackEx) {
                        log.error("FAILED TO ROLLBACK TRANSACTION: {}", sanitizeForLog(rollbackEx.getMessage()));
                    }
                    throw txEx;
                } finally {
                    try {
                        connection.setAutoCommit(true);
                    } catch (Exception autoCommitEx) {
                        log.warn("FAILED TO RESTORE AUTOCOMMIT: {}", sanitizeForLog(autoCommitEx.getMessage()));
                    }
                }
            }

            long elapsedSeconds = Duration.between(start, Instant.now()).toSeconds();
            long executionSpeed = elapsedSeconds == 0 ? executedCount : executedCount / Math.max(elapsedSeconds, 1);

            Map<String, Object> finalMap = JOB_STATUS.computeIfAbsent(jobId, k -> new ConcurrentHashMap<>());
            finalMap.put("status", "COMPLETED");
            finalMap.put("progress", 100);
            finalMap.put("processedCount", processedCount);
            finalMap.put("executedCount", executedCount);
            finalMap.put("totalStatements", processedCount);
            finalMap.put("executionSpeed", executionSpeed);
            finalMap.put("completedAt", System.currentTimeMillis());
            finalMap.put("elapsedSeconds", elapsedSeconds);
            finalMap.put("etaSeconds", 0);
            finalMap.put("message", "Execution successfully finished.");

            insertExecutionLog(
                    jobId, userId, clientIp, hdfsFilename, "FILE", "SUCCESS",
                    processedCount, processedCount, executedCount,
                    insertCount, updateCount, deleteCount, otherCount,
                    null, null, null, null, executionSpeed, elapsedSeconds, null
            );

        } catch (Exception e) {
            long elapsedSeconds = Duration.between(start, Instant.now()).toSeconds();
            long estimatedTotal = bytesRead == 0 ? processedCount : (totalBytes * processedCount) / Math.max(bytesRead, 1);

            Map<String, Object> failMap = JOB_STATUS.computeIfAbsent(jobId, k -> new ConcurrentHashMap<>());
            failMap.put("status", "FAILED");
            failMap.put("message", e.getMessage());
            failMap.put("failedLine", failedLine);
            failMap.put("failedSql", failedSql != null ? failedSql : "Parsing Failure");
            failMap.put("totalStatements", Math.max(processedCount, estimatedTotal));

            insertExecutionLog(
                    jobId, userId, clientIp, hdfsFilename, "FILE", "FAILED",
                    Math.max(processedCount, estimatedTotal), processedCount, executedCount,
                    insertCount, updateCount, deleteCount, otherCount,
                    failedLine, failedSql, e.getClass().getSimpleName(), e.getMessage(),
                    0, elapsedSeconds, null
            );
            log.error("ASYNC SQL TRANSACTION FAILURE: {}", sanitizeForLog(e.getMessage()));
        } finally {
            if (sqlFile != null) {
                try {
                    Files.deleteIfExists(sqlFile.toPath());
                } catch (Exception ex) {
                    log.error("FAILED TO PURGE TEMP FILE: {}", sanitizeForLog(ex.getMessage()));
                }
            }
        }
    }
}