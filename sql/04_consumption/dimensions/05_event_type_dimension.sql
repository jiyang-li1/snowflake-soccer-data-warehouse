USE SCHEMA soccer.consumption;

CREATE OR REPLACE TABLE event_type_dim (
    event_type_id INT PRIMARY KEY,
    event_name TEXT NOT NULL
);

INSERT INTO event_type_dim
SELECT DISTINCT event_type_id, event_name FROM soccer.clean.event_clean_tbl;
