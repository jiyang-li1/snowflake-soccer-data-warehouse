-- Run after the full build, before installing the optional operations layer.
SELECT match_id FROM (
    SELECT match_id, 1 AS delta FROM soccer.raw.match_raw_tbl
    UNION ALL
    SELECT match_id, -1 FROM soccer.consumption.match_fact
)
GROUP BY match_id HAVING SUM(delta) <> 0 OR COUNT(*) <> 2;

SELECT m.match_id FROM soccer.consumption.match_fact m
LEFT JOIN soccer.consumption.event_fact e ON e.match_id = m.match_id
GROUP BY m.match_id, m.event_count
HAVING COUNT(e.event_id) <> m.event_count OR COUNT(DISTINCT e.event_id) <> m.event_count;

SELECT e.match_id, e.event_id FROM soccer.consumption.event_fact e
LEFT JOIN soccer.consumption.match_fact m ON m.match_id = e.match_id
WHERE m.match_id IS NULL OR e.team_id NOT IN (m.home_team_id, m.away_team_id);
