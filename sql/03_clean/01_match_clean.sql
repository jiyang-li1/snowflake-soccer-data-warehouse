-- Use the score through extra time for goals. Shootouts determine advancement only.
CREATE OR REPLACE VIEW soccer.clean.v_match_rows AS
WITH parsed AS (
    SELECT match_id, payload:kickoff_utc::TIMESTAMP_NTZ AS kickoff_utc,
           payload:competition_id::INT AS competition_id, payload:competition::TEXT AS competition_name,
           payload:season_id::INT AS season_id, NULLIF(TRIM(payload:venue::TEXT), '') AS venue_name,
           payload:referee_id::INT AS referee_id, payload:duration::TEXT AS duration_type,
           payload:home.id::INT AS home_team_id, payload:home.name::TEXT AS home_name,
           payload:away.id::INT AS away_team_id, payload:away.name::TEXT AS away_name,
           payload:home.goals::INT AS home_goals, payload:away.goals::INT AS away_goals,
           payload:home.shootout::INT AS home_penalties, payload:away.shootout::INT AS away_penalties,
           payload:source_winner::INT AS source_winner_id,
           ARRAY_SIZE(payload:events) AS event_count
    FROM soccer.raw.match_raw_tbl
)
SELECT p.*, kickoff_utc::DATE AS event_date,
       CASE
           WHEN duration_type = 'Penalties' THEN IFF(home_penalties > away_penalties, home_team_id, away_team_id)
           WHEN home_goals > away_goals THEN home_team_id
           WHEN away_goals > home_goals THEN away_team_id
       END AS winner_team_id
FROM parsed p;

CREATE OR REPLACE TRANSIENT TABLE soccer.clean.match_detail_clean AS
SELECT * FROM soccer.clean.v_match_rows;
