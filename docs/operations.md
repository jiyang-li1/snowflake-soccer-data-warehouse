# Operating the soccer warehouse

## Install once

1. Complete the [full build](../README.md#run-the-warehouse) through the facts with the current scripts. Validate the baseline before adding more files. Use the current SOCCER schema and transformation views. Pause writers during setup.
2. Use a single deployment role with access to the stage, format, source and target objects. It needs schema and object creation privileges, permission to enable change tracking on the raw table, and the account privileges `EXECUTE TASK` and `EXECUTE MANAGED TASK` for serverless execution. Restrict procedure usage to operators since the procedures run with owner rights.
3. Run scripts 01 through 04 in [sql/07_operations](../sql/07_operations) in order. The stream starts at the current raw version. Installing it after a partial build will not repair missing baseline rows.
4. Run the manual calls below in a fresh session with autocommit enabled, outside any enclosing transaction. Keep scheduled tasks suspended while testing.

```sql
CALL soccer.ops.ingest_files();
CALL soccer.ops.refresh_changes();
CALL soccer.ops.audit_warehouse();
```

With an unchanged baseline, expect `NO_CHANGES` and then `SUCCESS` for the sample or `WARN` for the complete snapshot. The ingest call confirms COPY completed even when it found no new files.

## Acceptance test with the bundled JSON

Use a dedicated sample environment and empty stage prefix. This test uses the same three fixtures as the full build, uploaded in two batches.

| Action | Expected result |
| --- | --- |
| Build with files 01 and 02 only. Skip the three-file assertions. Install operations and run the manual calls. | 2 matches and 1,795 selected events. The stream is empty. |
| Upload file 03 under the same prefix. Call ingest, then inspect the stream with the monitor queries. | One pending insert. Reading the stream does not consume it. |
| Call refresh and audit. Run [sample checks](../sql/06_validation/02_sample_checks.sql). | 3 matches, 2,380 selected events, zero discrepancies and seven audit results. |
| Repeat the manual calls without uploading files. | Unchanged counts and no duplicate facts. |

```sql
SELECT COUNT(*) AS matches FROM soccer.consumption.match_fact;
SELECT COUNT(*) AS events FROM soccer.consumption.event_fact;
```

To test rejection and recovery in that sample environment, run the following statements **one section at a time**. The first refresh is expected to raise an error. Keep ingestion suspended throughout. The predicates target the sample's third match.

```sql
-- 1. Simulate a bad correction to the World Cup final.
UPDATE soccer.raw.match_raw_tbl
SET payload = OBJECT_INSERT(payload::OBJECT, 'duration', 'Invalid', TRUE)
WHERE match_id = 2058017;
CALL soccer.ops.refresh_changes();
```

Inspect the latest `FAILED` refresh in [the monitor](../sql/07_operations/05_monitor.sql). The raw correction is committed separately. The published match should still show `Regular` as the duration, and the stream should retain the change.

```sql
-- 2. Restore the fixture, retry and verify the final state.
UPDATE soccer.raw.match_raw_tbl
SET payload = OBJECT_INSERT(payload::OBJECT, 'duration', 'Regular', TRUE)
WHERE match_id = 2058017;
CALL soccer.ops.refresh_changes();
CALL soccer.ops.audit_warehouse();
```

## Start and stop

Resuming tasks incurs serverless compute charges. The initial size is XSMALL. Resume the child before its root. Avoid manual refreshes while the graph is running.

```sql
ALTER TASK soccer.ops.refresh_task RESUME;
ALTER TASK soccer.ops.ingest_task RESUME;
ALTER TASK soccer.ops.audit_task RESUME;
```

The ingest root runs every 15 minutes. Its child checks the stream after each successful copy. The independent audit runs at 02:05 UTC, including days without new data. An audit during the interval between copy and refresh can show a temporary mismatch. Recheck after the refresh completes. The root and audit tasks are configured to suspend after three consecutive failures.

```sql
ALTER TASK soccer.ops.ingest_task SUSPEND;
ALTER TASK soccer.ops.refresh_task SUSPEND;
ALTER TASK soccer.ops.audit_task SUSPEND;
```

Wait for active runs to finish before maintenance. Recreating tasks requires resuming them again.

## File and transaction rules

- Use new, immutable stage paths for new files. COPY uses the existing raw table's load metadata. Do not force reloads or rely on overwriting a staged filename for corrections. Removing a staged file does not delete a raw record.
- For a correction, update the existing raw row by Wyscout match ID. A standard stream also captures explicit raw deletes. Keep the authoritative input synchronized for future rebuilds. Uploading the same match under another filename creates a duplicate key and blocks refresh. Never mix the sample and full prefixes.
- The refresh captures both sides of updates. It deletes old fact and clean rows for changed keys, rebuilds them from current raw data and inserts missing dimension members. Unused dimension records remain available. Calendar generation and some checks can still scan historical data.
- The transaction includes stream consumption, warehouse writes and batch checks. On failure, the procedure rolls back, logs the error separately and raises it to the caller. A rejected change blocks the batch until corrected. Avoid concurrent raw edits during a refresh.

## What to investigate

Run [05_monitor.sql](../sql/07_operations/05_monitor.sql) for history and current issues. `RUN_LOG` records nonempty refresh attempts and completed audits. `QUALITY_HISTORY` stores the affected match count and one example per rule per audit. Inspect task history for COPY failures and errors before a log entry was written. Monitoring stays inside Snowflake. No external notifications are configured.

| Rule | Severity | Meaning |
| --- | --- | --- |
| MATCH_KEYS | Error | A match is missing or duplicated across raw, clean and fact tables. |
| MATCH_FIELDS | Error | Invalid score, duration, participants, event count or shootout. |
| EVENT_KEYS | Error | Counts or identifiers differ between selected events and facts. |
| EVENT_VALUES | Error | Unrecognized period, negative clock, missing match or wrong team. |
| SOURCE_WINNER | Warning | The score-derived winner differs from the supplied winner. |
| PLAYER_LOOKUP | Warning | A roster ID lacks a player name. Anonymous event actors are allowed. |
| COORDINATES | Warning | A reported starting coordinate falls outside the 0–100 range. |

A warning allows publication. An error rejects affected refreshes. A daily audit records its findings before reporting failure. Check stream staleness and the latest successful audit time even when all previous counts were zero.

## Recovery and rebuilds

For a bad input, correct the raw record or resolve the COPY failure, retry the manual calls, review the audit and resume any suspended tasks. Do not recreate a healthy stream to clear a backlog.

If the stream is stale or the raw table must be replaced, suspend tasks and pause uploads. Reconcile staged files with the intended source, including corrections and deletions. Rebuild and validate the complete baseline. Only then reset the stream with the statement below. It discards the old offset. Reinstall the operations scripts if needed, run the manual checks, then resume tasks.

```sql
CREATE OR REPLACE STREAM soccer.ops.raw_changes ON TABLE soccer.raw.match_raw_tbl;
```

See Snowflake's [stream transaction semantics](https://docs.snowflake.com/en/user-guide/streams-intro), [task privileges and scheduling](https://docs.snowflake.com/en/sql-reference/sql/create-task) and [file load metadata](https://docs.snowflake.com/en/user-guide/data-load-considerations-load).
