USE SCHEMA soccer.consumption;

-- Use full_dt to look up the date key for each match.
CREATE OR REPLACE TABLE date_dim (
    date_id INT PRIMARY KEY,
    full_dt DATE,
    day INT,
    month INT,
    year INT,
    quarter INT,
    dayofweek INT,
    dayofmonth INT,
    dayofyear INT,
    dayofweekname VARCHAR(3),
    isweekend BOOLEAN
);
