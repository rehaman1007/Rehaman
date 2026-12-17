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