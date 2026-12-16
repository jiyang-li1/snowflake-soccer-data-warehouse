USE SCHEMA soccer.ops;

-- Latest completed audit, including rules with zero failures.
SELECT checked_at, rule_name, severity, affected_matches, example_match_id
FROM quality_history
QUALIFY ROW_NUMBER() OVER (PARTITION BY rule_name ORDER BY checked_at DESC) = 1
ORDER BY affected_matches DESC, rule_name;

SELECT * FROM run_log ORDER BY started_at DESC LIMIT 50;

-- Inspect current issues and pending source changes without consuming the stream.
SELECT * FROM quality_issues ORDER BY rule_name, match_id LIMIT 100;
SELECT METADATA$ACTION AS change_action, COUNT(*) AS pending_rows
FROM raw_changes GROUP BY METADATA$ACTION;
SHOW STREAMS LIKE 'RAW_CHANGES' IN SCHEMA soccer.ops;

-- Includes COPY errors, skipped child runs and failures before procedure logging.
SELECT name, scheduled_time, state, error_message
FROM TABLE(soccer.information_schema.task_history(
    SCHEDULED_TIME_RANGE_START => DATEADD(day, -1, CURRENT_TIMESTAMP()),
    RESULT_LIMIT => 1000
))
WHERE database_name = 'SOCCER' AND schema_name = 'OPS'
ORDER BY scheduled_time DESC;
