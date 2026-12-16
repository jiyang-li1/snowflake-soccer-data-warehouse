USE SCHEMA soccer.consumption;

CREATE OR REPLACE VIEW v_match_rows AS
SELECT m.match_id, d.date_id, m.kickoff_utc, m.competition_id, m.season_id,
       v.venue_id, m.referee_id, m.home_team_id, m.away_team_id,
       m.home_goals, m.away_goals, m.home_penalties, m.away_penalties,
       m.duration_type, m.winner_team_id, m.event_count
FROM soccer.clean.match_detail_clean m
JOIN date_dim d ON d.full_dt = m.event_date
LEFT JOIN venue_dim v ON v.venue_name = m.venue_name;

INSERT OVERWRITE INTO match_fact SELECT * FROM v_match_rows;
