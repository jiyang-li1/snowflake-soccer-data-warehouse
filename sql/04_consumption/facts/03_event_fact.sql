USE SCHEMA soccer.consumption;

CREATE OR REPLACE TABLE event_fact (
    match_id INT NOT NULL REFERENCES match_fact (match_id),
    event_id INT NOT NULL,
    event_type_id INT NOT NULL REFERENCES event_type_dim (event_type_id),
    detail TEXT,
    period_code TEXT NOT NULL,
    period_seconds FLOAT NOT NULL,
    team_id INT NOT NULL REFERENCES team_dim (team_id),
    player_id INT REFERENCES player_dim (player_id),
    start_x FLOAT,
    start_y FLOAT,
    tags ARRAY,
    PRIMARY KEY (match_id, event_id)
);

CREATE OR REPLACE VIEW v_event_rows AS
SELECT match_id, event_id, event_type_id, detail, period_code, period_seconds,
       team_id, player_id, start_x, start_y, tags
FROM soccer.clean.event_clean_tbl;

INSERT INTO event_fact SELECT * FROM v_event_rows;
