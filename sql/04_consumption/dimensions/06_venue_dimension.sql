USE SCHEMA soccer.consumption;

CREATE OR REPLACE TABLE venue_dim (
    venue_id INT AUTOINCREMENT PRIMARY KEY,
    venue_name TEXT NOT NULL
);

INSERT INTO venue_dim (venue_name)
SELECT DISTINCT venue_name FROM soccer.clean.match_detail_clean WHERE venue_name IS NOT NULL;
