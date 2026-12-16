-- One row per selected Wyscout event. The clock restarts in each period.
CREATE OR REPLACE VIEW soccer.clean.v_event_rows AS
SELECT r.match_id, e.value:id::INT AS event_id, e.value:type_id::INT AS event_type_id,
       e.value:type_name::TEXT AS event_name, e.value:detail::TEXT AS detail,
       e.value:period::TEXT AS period_code, e.value:seconds::FLOAT AS period_seconds,
       e.value:team_id::INT AS team_id, e.value:player_id::INT AS player_id,
       e.value:x::FLOAT AS start_x, e.value:y::FLOAT AS start_y,
       e.value:tags::ARRAY AS tags
FROM soccer.raw.match_raw_tbl r,
LATERAL FLATTEN(INPUT => r.payload:events) e;

CREATE OR REPLACE TABLE soccer.clean.event_clean_tbl AS
SELECT * FROM soccer.clean.v_event_rows;
