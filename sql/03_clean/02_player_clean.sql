-- Keep match-specific team membership separate from a player's stable identity.
CREATE OR REPLACE VIEW soccer.clean.v_player_rows AS
SELECT r.match_id, p.value:team_id::INT AS team_id,
       p.value:player_id::INT AS player_id, p.value:name::TEXT AS player_name
FROM soccer.raw.match_raw_tbl r,
LATERAL FLATTEN(INPUT => r.payload:players) p;

CREATE OR REPLACE TABLE soccer.clean.player_clean_tbl AS
SELECT * FROM soccer.clean.v_player_rows;
