-- Install after a successful full build. Preserve the offset on redeploy.
CREATE SCHEMA IF NOT EXISTS soccer.ops;
USE SCHEMA soccer.ops;

CREATE STREAM IF NOT EXISTS raw_changes
    ON TABLE soccer.raw.match_raw_tbl
    APPEND_ONLY = FALSE;

-- Pre-create work tables so the refresh transaction contains no implicit DDL commits.
CREATE TRANSIENT TABLE IF NOT EXISTS changed_matches (
    batch_id TEXT NOT NULL,
    match_id INT NOT NULL
);

CREATE TABLE IF NOT EXISTS run_log (
    batch_id TEXT NOT NULL,
    operation TEXT NOT NULL,
    started_at TIMESTAMP_LTZ NOT NULL,
    finished_at TIMESTAMP_LTZ NOT NULL,
    status TEXT NOT NULL,
    changed_keys INT,
    details TEXT
);

CREATE TABLE IF NOT EXISTS quality_history (
    batch_id TEXT NOT NULL,
    checked_at TIMESTAMP_LTZ NOT NULL,
    rule_name TEXT NOT NULL,
    severity TEXT NOT NULL,
    affected_matches INT NOT NULL,
    example_match_id INT
);

-- This procedure is shared by the scheduled task and manual runs.
-- COPY tracks file loads on the existing raw table. Never force a replay here.
CREATE OR REPLACE PROCEDURE ingest_files()
RETURNS TEXT
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
BEGIN
    COPY INTO soccer.raw.match_raw_tbl FROM (
        SELECT t.$1:match_id::INT, t.$1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER,
               METADATA$FILE_CONTENT_KEY, METADATA$FILE_LAST_MODIFIED
        FROM @soccer.land.match_stage/matches/ t
    )
    FILE_FORMAT = (FORMAT_NAME = 'soccer.land.match_json')
    ON_ERROR = ABORT_STATEMENT;
    RETURN 'COPY completed';
END;
$$;
