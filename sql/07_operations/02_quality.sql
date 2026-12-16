USE SCHEMA soccer.ops;

CREATE OR REPLACE VIEW quality_rules (rule_name, severity) AS
SELECT * FROM VALUES
    ('MATCH_KEYS', 'ERROR'),
    ('MATCH_FIELDS', 'ERROR'),
    ('EVENT_KEYS', 'ERROR'),
    ('EVENT_VALUES', 'ERROR'),
    ('SOURCE_WINNER', 'WARN'),
    ('PLAYER_LOOKUP', 'WARN'),
    ('COORDINATES', 'WARN');

CREATE OR REPLACE VIEW quality_issues (rule_name, match_id) AS
WITH match_keys AS (
    SELECT match_id, 1 AS raw_n, 0 AS clean_n, 0 AS fact_n FROM soccer.raw.match_raw_tbl
    UNION ALL
    SELECT match_id, 0, 1, 0 FROM soccer.clean.match_detail_clean
    UNION ALL
    SELECT match_id, 0, 0, 1 FROM soccer.consumption.match_fact
), event_keys AS (
    SELECT match_id, event_id, 1 AS delta FROM soccer.clean.event_clean_tbl
    UNION ALL
    SELECT match_id, event_id, -1 FROM soccer.consumption.event_fact
), broken_events AS (
    SELECT match_id FROM event_keys
    GROUP BY match_id, event_id HAVING COUNT(*) <> 2 OR SUM(delta) <> 0
    UNION
    SELECT m.match_id FROM soccer.consumption.match_fact m
    LEFT JOIN soccer.consumption.event_fact e ON m.match_id = e.match_id
    GROUP BY m.match_id, m.event_count HAVING COUNT(e.event_id) <> m.event_count
)
SELECT 'MATCH_KEYS', match_id FROM match_keys GROUP BY match_id
HAVING SUM(raw_n) <> 1 OR SUM(clean_n) <> 1 OR SUM(fact_n) <> 1
UNION ALL
SELECT 'MATCH_FIELDS', match_id FROM soccer.clean.match_detail_clean
WHERE home_team_id = away_team_id OR home_goals < 0 OR away_goals < 0 OR event_count <= 0
   OR duration_type NOT IN ('Regular', 'ExtraTime', 'Penalties')
   OR (duration_type = 'Penalties' AND (home_goals <> away_goals OR home_penalties = away_penalties
       OR COALESCE(home_penalties, -1) < 0 OR COALESCE(away_penalties, -1) < 0))
UNION ALL
SELECT 'EVENT_KEYS', match_id FROM broken_events
UNION ALL
SELECT DISTINCT 'EVENT_VALUES', e.match_id FROM soccer.consumption.event_fact e
LEFT JOIN soccer.consumption.match_fact m ON m.match_id = e.match_id
WHERE m.match_id IS NULL OR e.team_id NOT IN (m.home_team_id, m.away_team_id)
   OR e.period_seconds < 0 OR e.period_code NOT IN ('1H', '2H', 'E1', 'E2', 'P')
UNION ALL
SELECT 'SOURCE_WINNER', match_id FROM soccer.clean.match_detail_clean
WHERE source_winner_id IS DISTINCT FROM winner_team_id
UNION ALL
SELECT DISTINCT 'PLAYER_LOOKUP', p.match_id FROM soccer.clean.player_clean_tbl p
LEFT JOIN soccer.consumption.player_dim d ON d.player_id = p.player_id
WHERE d.player_name IS NULL
UNION ALL
SELECT DISTINCT 'COORDINATES', match_id FROM soccer.consumption.event_fact
WHERE start_x NOT BETWEEN 0 AND 100 OR start_y NOT BETWEEN 0 AND 100;

CREATE OR REPLACE PROCEDURE audit_warehouse()
RETURNS TEXT
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
DECLARE
    run_id TEXT DEFAULT UUID_STRING();
    started TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    outcome TEXT;
    audit_failed EXCEPTION (-20002, 'Quality errors detected. Inspect SOCCER.OPS.QUALITY_HISTORY.');
BEGIN
    BEGIN TRANSACTION;
    INSERT INTO soccer.ops.quality_history
    SELECT :run_id, CURRENT_TIMESTAMP(), r.rule_name, r.severity,
           COUNT(DISTINCT i.match_id), MIN(i.match_id)
    FROM soccer.ops.quality_rules r
    LEFT JOIN soccer.ops.quality_issues i ON i.rule_name = r.rule_name
    GROUP BY r.rule_name, r.severity;

    SELECT CASE WHEN MAX(IFF(severity = 'ERROR', affected_matches, 0)) > 0 THEN 'FAILED'
                WHEN MAX(affected_matches) > 0 THEN 'WARN' ELSE 'SUCCESS' END
    INTO :outcome FROM soccer.ops.quality_history WHERE batch_id = :run_id;

    INSERT INTO soccer.ops.run_log VALUES
        (:run_id, 'AUDIT', :started, CURRENT_TIMESTAMP(), :outcome, NULL, NULL);
    COMMIT;
    -- Keep the audit evidence even when the task reports a failure.
    IF (outcome = 'FAILED') THEN
        RAISE audit_failed;
    END IF;
    RETURN outcome;
END;
$$;
