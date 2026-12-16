USE SCHEMA soccer.consumption;

-- International tournaments can assign a nominal home side at a neutral venue.
SELECT c.competition_name, COUNT(*) AS played,
       SUM(IFF(home_team_id = winner_team_id, 1, 0)) AS home_wins,
       SUM(IFF(away_team_id = winner_team_id, 1, 0)) AS away_wins,
       COUNT(*) - COUNT(winner_team_id) AS draws,
       ROUND(AVG(home_goals - away_goals), 2) AS mean_home_margin
FROM match_fact m
JOIN competition_dim c ON c.competition_id = m.competition_id
WHERE c.competition_name NOT IN ('World Cup', 'European Championship')
GROUP BY c.competition_name ORDER BY mean_home_margin DESC;
