package com.poc.eligibilityservice.selfhealing;

import jakarta.annotation.PreDestroy;
import java.util.List;
import java.util.Map;
import java.util.concurrent.*;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

@Service
public class IncidentService {
    private final JdbcTemplate jdbc;
    private final ThreadPoolExecutor worker = new ThreadPoolExecutor(1, 1, 0, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(256), new ThreadPoolExecutor.AbortPolicy());
    public IncidentService(JdbcTemplate jdbc) { this.jdbc = jdbc; }
    public void capture(Throwable error, String correlationId) {
        try {
            worker.execute(() -> {
                try { IncidentCapture.from(error, correlationId).ifPresent(this::persist); }
                catch (RuntimeException e) { LoggerFactory.getLogger(getClass()).error("Incident persistence failed", e); }
            });
        } catch (RejectedExecutionException e) { LoggerFactory.getLogger(getClass()).warn("Incident queue unavailable; original exception remains in Loki"); }
    }
    void persist(IncidentCapture c) {
        jdbc.update("""
            WITH accepted AS (
                INSERT INTO embedded_healing_occurrences(fingerprint, correlation_id)
                VALUES (?, ?) ON CONFLICT DO NOTHING RETURNING fingerprint
            )
            INSERT INTO embedded_healing_incidents(fingerprint, exception_type, exception_message,
                class_name, method_name, line_number, stack_trace, correlation_id)
            SELECT fingerprint, ?, ?, ?, ?, ?, ?, ? FROM accepted
            ON CONFLICT (fingerprint) DO UPDATE SET
                occurrence_count = embedded_healing_incidents.occurrence_count + 1,
                last_seen = now(), correlation_id = EXCLUDED.correlation_id,
                stack_trace = EXCLUDED.stack_trace, exception_message = EXCLUDED.exception_message
            """, c.fingerprint(), c.correlationId(), c.exceptionType(), c.message(), c.className(),
                c.methodName(), c.lineNumber(), c.stackTrace(), c.correlationId());
    }
    public List<Map<String,Object>> incidents() {
        return jdbc.queryForList("SELECT incident_id, fingerprint, exception_type, exception_message, class_name, method_name, line_number, stack_trace, correlation_id, occurrence_count, first_seen, last_seen, status, ai_analysis::text AS ai_analysis, analysis_attempts, analysis_error, analyzed_at, fix_status, fix_error, fix_workspace, pr_url FROM embedded_healing_incidents ORDER BY incident_id");
    }
    @PreDestroy public void shutdown() {
        worker.shutdown();
        try { if (!worker.awaitTermination(5, TimeUnit.SECONDS)) worker.shutdownNow(); }
        catch (InterruptedException e) { worker.shutdownNow(); Thread.currentThread().interrupt(); }
    }
}
