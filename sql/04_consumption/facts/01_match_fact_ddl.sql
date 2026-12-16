USE SCHEMA soccer.consumption;

CREATE OR REPLACE TABLE match_fact (
    match_id INT PRIMARY KEY,
    date_id INT NOT NULL REFERENCES date_dim (date_id),
    kickoff_utc TIMESTAMP_NTZ NOT NULL,
    competition_id INT NOT NULL REFERENCES competition_dim (competition_id),
    season_id INT NOT NULL,
    venue_id INT REFERENCES venue_dim (venue_id),
    referee_id INT,
    home_team_id INT NOT NULL REFERENCES team_dim (team_id),
    away_team_id INT NOT NULL REFERENCES team_dim (team_id),
    home_goals INT NOT NULL,
    away_goals INT NOT NULL,
    home_penalties INT,
    away_penalties INT,
    duration_type TEXT NOT NULL,
    winner_team_id INT REFERENCES team_dim (team_id),
    event_count INT NOT NULL
);
