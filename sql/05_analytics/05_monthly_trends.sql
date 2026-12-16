USE SCHEMA soccer.consumption;

-- Compare goal rates within each competition across active calendar months.
WITH monthly AS (
    SELECT competition_id, DATE_TRUNC('month', kickoff_utc) AS month_start,
           COUNT(*) AS played, AVG(home_goals + away_goals) AS goal_rate
    FROM match_fact GROUP BY competition_id, DATE_TRUNC('month', kickoff_utc)
)
SELECT c.competition_name, m.month_start, m.played, ROUND(m.goal_rate, 2) AS goals_per_match,
       ROUND(m.goal_rate - LAG(m.goal_rate) OVER (
           PARTITION BY m.competition_id ORDER BY m.month_start
       ), 2) AS change_from_prior_month
FROM monthly m JOIN competition_dim c ON c.competition_id = m.competition_id
ORDER BY c.competition_name, m.month_start;
