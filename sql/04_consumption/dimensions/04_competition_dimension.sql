USE SCHEMA soccer.consumption;

CREATE OR REPLACE TABLE competition_dim (
    competition_id INT PRIMARY KEY,
    competition_name TEXT NOT NULL
);

INSERT INTO competition_dim
SELECT DISTINCT competition_id, competition_name FROM soccer.clean.match_detail_clean;
