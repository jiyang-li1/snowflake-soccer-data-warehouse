-- Full Wyscout snapshot only. Expect no rows.
WITH totals AS (
    SELECT COUNT(*) AS games, COUNT(DISTINCT match_id) AS unique_games,
           COUNT(DISTINCT competition_id) AS competitions,
           SUM(home_goals + away_goals) AS goals
    FROM soccer.consumption.match_fact
), actions AS (
    SELECT COUNT(*) AS event_rows FROM soccer.consumption.event_fact
)
SELECT * FROM totals CROSS JOIN actions
WHERE games <> 1941 OR unique_games <> 1941 OR competitions <> 7
   OR goals <> 5224 OR event_rows <> 1254614;
