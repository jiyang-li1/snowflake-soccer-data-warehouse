USE SCHEMA soccer.consumption;

CREATE OR REPLACE TABLE team_dim (
    team_id INT PRIMARY KEY,
    team_name TEXT NOT NULL
);

INSERT INTO team_dim
SELECT home_team_id AS team_id, home_name AS team_name FROM soccer.clean.match_detail_clean
UNION
SELECT away_team_id, away_name FROM soccer.clean.match_detail_clean;

CREATE OR REPLACE TABLE player_dim (
    player_id INT PRIMARY KEY,
    player_name TEXT
);

INSERT INTO player_dim
SELECT player_id, MAX(player_name) AS player_name
FROM soccer.clean.player_clean_tbl GROUP BY player_id;
