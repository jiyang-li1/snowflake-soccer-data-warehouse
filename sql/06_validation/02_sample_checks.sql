USE SCHEMA soccer.consumption;

-- Sample only. Check the shootout winner independently of the 2-2 score.
WITH expected (match_id, home_goals, away_goals, winner_team_id, events) AS (
    SELECT * FROM VALUES
        (2058012, 2, 2, 9598, 919),
        (2058015, 2, 1, 9598, 876),
        (2058017, 4, 2, 4418, 585)
), actual AS (
    SELECT m.match_id, m.home_goals, m.away_goals, m.winner_team_id, COUNT(e.event_id) AS events
    FROM match_fact m LEFT JOIN event_fact e ON m.match_id = e.match_id
    GROUP BY m.match_id, m.home_goals, m.away_goals, m.winner_team_id
)
SELECT x.*, a.match_id AS actual_id, a.events AS actual_events
FROM expected x FULL OUTER JOIN actual a ON a.match_id = x.match_id
WHERE x.match_id IS NULL OR a.match_id IS NULL OR x.home_goals <> a.home_goals
   OR x.away_goals <> a.away_goals OR x.events <> a.events
   OR x.winner_team_id IS DISTINCT FROM a.winner_team_id;
