-- All three tasks are created suspended. Suspend the root before redeployment.
USE SCHEMA soccer.ops;

CREATE OR REPLACE TASK ingest_task
    USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE = 'XSMALL'
    SCHEDULE = '15 MINUTE'
    SUSPEND_TASK_AFTER_NUM_FAILURES = 3
AS CALL soccer.ops.ingest_files();

CREATE OR REPLACE TASK refresh_task
    USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE = 'XSMALL'
    AFTER soccer.ops.ingest_task
    WHEN SYSTEM$STREAM_HAS_DATA('SOCCER.OPS.RAW_CHANGES')
AS CALL soccer.ops.refresh_changes();

-- Independent audit still runs when the ingestion graph fails or has no files.
CREATE OR REPLACE TASK audit_task
    USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE = 'XSMALL'
    SCHEDULE = 'USING CRON 5 2 * * * UTC'
    SUSPEND_TASK_AFTER_NUM_FAILURES = 3
AS CALL soccer.ops.audit_warehouse();

-- Opt in only after manual tests. Resume the child before the root.
-- ALTER TASK soccer.ops.refresh_task RESUME;
-- ALTER TASK soccer.ops.ingest_task RESUME;
-- ALTER TASK soccer.ops.audit_task RESUME;
