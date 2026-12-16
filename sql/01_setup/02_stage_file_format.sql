USE SCHEMA soccer.land;

CREATE OR REPLACE FILE FORMAT match_json TYPE = JSON STRIP_NULL_VALUES = TRUE;
CREATE STAGE IF NOT EXISTS match_stage;

-- Upload either sample JSON or compressed batches to this prefix before previewing.
LIST @match_stage/matches/;
SELECT t.$1:match_id AS match_id, t.$1:competition AS competition,
       ARRAY_SIZE(t.$1:events) AS event_count, METADATA$FILENAME AS file_name
FROM @match_stage/matches/ (FILE_FORMAT => 'match_json') t
LIMIT 5;
