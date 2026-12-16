USE SCHEMA soccer.consumption;

-- Count open-play shots, direct free-kick shots and in-game penalties.
WITH attempts AS (
    SELECT player_id, team_id, COUNT(*) AS shots, COUNT(DISTINCT match_id) AS matches_with_shots
    FROM event_fact
    WHERE period_code <> 'P' AND player_id IS NOT NULL
      AND detail IN ('Shot', 'Free kick shot', 'Penalty')
    GROUP BY player_id, team_id
)
SELECT DENSE_RANK() OVER (ORDER BY a.shots DESC) AS shot_rank,
       a.player_id, p.player_name, t.team_name, a.shots, a.matches_with_shots
FROM attempts a
JOIN player_dim p ON p.player_id = a.player_id
JOIN team_dim t ON t.team_id = a.team_id
QUALIFY shot_rank <= 10
ORDER BY shot_rank, a.player_id, t.team_name;
