-- Source IDs survive changes in physical packaging and row order.
CREATE OR REPLACE TRANSIENT TABLE soccer.raw.match_raw_tbl (
    match_id INT NOT NULL,
    payload VARIANT NOT NULL,
    file_name TEXT NOT NULL,
    file_row INT NOT NULL,
    file_hash TEXT NOT NULL,
    modified_at TIMESTAMP_NTZ NOT NULL
);

COPY INTO soccer.raw.match_raw_tbl FROM (
    SELECT t.$1:match_id::INT, t.$1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER,
           METADATA$FILE_CONTENT_KEY, METADATA$FILE_LAST_MODIFIED
    FROM @soccer.land.match_stage/matches/ t
)
FILE_FORMAT = (FORMAT_NAME = 'soccer.land.match_json')
ON_ERROR = ABORT_STATEMENT;

SELECT COUNT(*) AS match_count, SUM(ARRAY_SIZE(payload:events)) AS event_count
FROM soccer.raw.match_raw_tbl;
