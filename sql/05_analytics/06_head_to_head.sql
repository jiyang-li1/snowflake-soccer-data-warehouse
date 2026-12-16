USE SCHEMA soccer.consumption;

-- Normalize team order so the same pairing appears once across fixtures.
WITH pairings AS (
    SELECT LEAST(a.team_name, b.team_name) AS first_name,
           GREATEST(a.team_name, b.team_name) AS second_name,
           w.team_name AS winner_name
    FROM match_fact m
    JOIN team_dim a ON a.team_id = m.home_team_id
    JOIN team_dim b ON b.team_id = m.away_team_id
    LEFT JOIN team_dim w ON w.team_id = m.winner_team_id
)
SELECT first_name, second_name, COUNT(*) AS meetings,
       SUM(IFF(winner_name = first_name, 1, 0)) AS first_wins,
       SUM(IFF(winner_name = second_name, 1, 0)) AS second_wins,
       COUNT(*) - COUNT(winner_name) AS without_winner
FROM pairings
GROUP BY first_name, second_name
ORDER BY meetings DESC, first_name, second_name;
