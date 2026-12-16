USE SCHEMA soccer.consumption;

-- Build a continuous calendar. YYYYMMDD keys stay stable across reloads.
CREATE OR REPLACE VIEW v_calendar
    (date_id, full_dt, day, month, year, quarter, dayofweek, dayofmonth,
     dayofyear, dayofweekname, isweekend) AS
WITH RECURSIVE calendar(dt, last_dt) AS (
    SELECT MIN(event_date), MAX(event_date) FROM soccer.clean.match_detail_clean
    UNION ALL
    SELECT DATEADD(day, 1, dt), last_dt FROM calendar WHERE dt < last_dt
)
SELECT TO_CHAR(dt, 'YYYYMMDD')::INT, dt, DAY(dt), MONTH(dt), YEAR(dt),
       QUARTER(dt), DAYOFWEEKISO(dt), DAY(dt), DAYOFYEAR(dt), DAYNAME(dt),
       DAYOFWEEKISO(dt) >= 6
FROM calendar WHERE dt IS NOT NULL;

INSERT OVERWRITE INTO date_dim
SELECT * FROM v_calendar;
