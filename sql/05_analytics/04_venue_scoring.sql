USE SCHEMA soccer.consumption;

SELECT v.venue_name, COUNT(*) AS games,
       ROUND(AVG(home_goals + away_goals), 2) AS goals_per_game
FROM match_fact m JOIN venue_dim v ON v.venue_id = m.venue_id
GROUP BY v.venue_name ORDER BY goals_per_game DESC, v.venue_name;
