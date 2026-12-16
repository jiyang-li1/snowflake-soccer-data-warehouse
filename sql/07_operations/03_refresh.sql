USE SCHEMA soccer.ops;

CREATE OR REPLACE PROCEDURE refresh_changes()
RETURNS TEXT
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
DECLARE
    run_id TEXT DEFAULT UUID_STRING();
    started TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    key_count INT DEFAULT 0;
    reason TEXT;
    warning_count INT DEFAULT 0;
    quality_failed EXCEPTION (-20001, 'Refresh rejected. Inspect SOCCER.OPS.RUN_LOG.');
BEGIN
    BEGIN TRANSACTION;
    -- Both halves of updates matter when a correction changes a source key.
    INSERT INTO soccer.ops.changed_matches
    SELECT DISTINCT :run_id, match_id
    FROM soccer.ops.raw_changes;
    key_count := SQLROWCOUNT;

    IF (key_count = 0) THEN
        COMMIT;
        RETURN 'NO_CHANGES';
    END IF;

    -- Rebuild complete match slices, including removal of obsolete players and events.
    DELETE FROM soccer.consumption.event_fact
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);
    DELETE FROM soccer.consumption.match_fact
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);
    DELETE FROM soccer.clean.event_clean_tbl
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);
    DELETE FROM soccer.clean.player_clean_tbl
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);
    DELETE FROM soccer.clean.match_detail_clean
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);

    INSERT INTO soccer.clean.match_detail_clean
    SELECT * FROM soccer.clean.v_match_rows
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);
    INSERT INTO soccer.clean.player_clean_tbl
    SELECT * FROM soccer.clean.v_player_rows
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);
    INSERT INTO soccer.clean.event_clean_tbl
    SELECT * FROM soccer.clean.v_event_rows
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);

    -- Retain assigned surrogate keys. Extend the date range across gaps.
    MERGE INTO soccer.consumption.date_dim t
    USING soccer.consumption.v_calendar s ON t.date_id = s.date_id
    WHEN NOT MATCHED THEN INSERT ALL BY NAME;

    MERGE INTO soccer.consumption.team_dim t
    USING (
        SELECT home_team_id AS team_id, home_name AS team_name FROM soccer.clean.match_detail_clean WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id)
        UNION
        SELECT away_team_id, away_name FROM soccer.clean.match_detail_clean WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id)
    ) s ON t.team_id = s.team_id
    WHEN NOT MATCHED THEN INSERT (team_id, team_name) VALUES (s.team_id, s.team_name);

    MERGE INTO soccer.consumption.player_dim t
    USING (
        SELECT player_id, MAX(player_name) AS player_name
        FROM soccer.clean.player_clean_tbl WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id) GROUP BY player_id
    ) s ON t.player_id = s.player_id
    WHEN MATCHED AND s.player_name IS NOT NULL THEN UPDATE SET player_name = s.player_name
    WHEN NOT MATCHED THEN INSERT (player_id, player_name) VALUES (s.player_id, s.player_name);

    MERGE INTO soccer.consumption.competition_dim t
    USING (
        SELECT DISTINCT competition_id, competition_name FROM soccer.clean.match_detail_clean WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id)
    ) s ON t.competition_id = s.competition_id
    WHEN NOT MATCHED THEN INSERT (competition_id, competition_name) VALUES (s.competition_id, s.competition_name);

    MERGE INTO soccer.consumption.event_type_dim t
    USING (
        SELECT DISTINCT event_type_id, event_name FROM soccer.clean.event_clean_tbl WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id)
    ) s ON t.event_type_id = s.event_type_id
    WHEN NOT MATCHED THEN INSERT (event_type_id, event_name) VALUES (s.event_type_id, s.event_name);

    MERGE INTO soccer.consumption.venue_dim t
    USING (
        SELECT DISTINCT venue_name FROM soccer.clean.match_detail_clean WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id) AND venue_name IS NOT NULL
    ) s ON t.venue_name = s.venue_name
    WHEN NOT MATCHED THEN INSERT (venue_name) VALUES (s.venue_name);

    INSERT INTO soccer.consumption.match_fact
    SELECT * FROM soccer.consumption.v_match_rows
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);

    INSERT INTO soccer.consumption.event_fact
    SELECT * FROM soccer.consumption.v_event_rows
    WHERE match_id IN (SELECT match_id FROM soccer.ops.changed_matches WHERE batch_id = :run_id);

    -- A deleted match has no remaining rows in any of the three layers.
    SELECT MIN(IFF(r.severity = 'ERROR', q.rule_name || ' at ' || q.match_id, NULL)),
           COALESCE(SUM(IFF(r.severity = 'WARN', 1, 0)), 0)
    INTO :reason, :warning_count
    FROM soccer.ops.quality_issues q
    JOIN soccer.ops.quality_rules r ON r.rule_name = q.rule_name
    JOIN soccer.ops.changed_matches c ON c.match_id = q.match_id
    WHERE c.batch_id = :run_id;

    IF (reason IS NOT NULL) THEN
        RAISE quality_failed;
    END IF;

    DELETE FROM soccer.ops.changed_matches WHERE batch_id = :run_id;
    INSERT INTO soccer.ops.run_log VALUES
        (:run_id, 'REFRESH', :started, CURRENT_TIMESTAMP(), IFF(:warning_count > 0, 'WARN', 'SUCCESS'),
         :key_count, 'Quality warnings: ' || :warning_count);
    COMMIT;
    RETURN run_id;
EXCEPTION
    WHEN OTHER THEN
        ROLLBACK;
        -- Log separately so a rejected batch leaves the stream offset unchanged.
        BEGIN TRANSACTION;
        INSERT INTO soccer.ops.run_log VALUES
            (:run_id, 'REFRESH', :started, CURRENT_TIMESTAMP(), 'FAILED', :key_count,
             COALESCE(:reason, :SQLERRM));
        COMMIT;
        RAISE;
END;
$$;
