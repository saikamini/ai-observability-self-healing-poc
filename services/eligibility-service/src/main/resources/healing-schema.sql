CREATE TABLE IF NOT EXISTS embedded_healing_incidents (
    incident_id BIGSERIAL PRIMARY KEY,
    fingerprint VARCHAR(64) NOT NULL UNIQUE,
    exception_type TEXT NOT NULL,
    exception_message TEXT,
    class_name TEXT NOT NULL,
    method_name TEXT NOT NULL,
    line_number INTEGER NOT NULL,
    stack_trace TEXT NOT NULL,
    correlation_id TEXT NOT NULL,
    occurrence_count BIGINT NOT NULL DEFAULT 1,
    first_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
    status TEXT NOT NULL DEFAULT 'DETECTED'
);
CREATE TABLE IF NOT EXISTS embedded_healing_occurrences (
    fingerprint VARCHAR(64) NOT NULL,
    correlation_id TEXT NOT NULL,
    PRIMARY KEY (fingerprint, correlation_id)
);

ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS ai_analysis JSONB;
ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS analysis_error TEXT;
ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS analysis_attempts INTEGER NOT NULL DEFAULT 0;
ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS analyzed_at TIMESTAMPTZ;

ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS fix_status TEXT;
ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS fix_error TEXT;
ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS fix_workspace TEXT;

ALTER TABLE embedded_healing_incidents ADD COLUMN IF NOT EXISTS pr_url TEXT;
