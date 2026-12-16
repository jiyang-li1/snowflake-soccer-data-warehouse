USE SCHEMA soccer.consumption;

-- Include shootout wins in advancement results. Ties count in the denominator.
WITH sides AS (
    SELECT competition_id, home_team_id AS team_id, winner_team_id, home_goals AS gf, away_goals AS ga FROM match_fact
    UNION ALL
    SELECT competition_id, away_team_id, winner_team_id, away_goals, home_goals FROM match_fact
)
SELECT c.competition_name, t.team_name, COUNT(*) AS played,
       SUM(IFF(s.team_id = winner_team_id, 1, 0)) AS wins,
       COUNT(*) - COUNT(winner_team_id) AS draws,
       SUM(gf) AS goals_for, SUM(ga) AS goals_against,
       ROUND(100.0 * SUM(IFF(s.team_id = winner_team_id, 1, 0)) / COUNT(*), 2) AS win_pct
FROM sides s
JOIN team_dim t ON t.team_id = s.team_id
JOIN competition_dim c ON c.competition_id = s.competition_id
GROUP BY c.competition_name, t.team_id, t.team_name
ORDER BY c.competition_name, win_pct DESC, goals_for DESC, t.team_name;
