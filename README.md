# Snowflake Soccer Data Warehouse

Explore **1,941 real matches, 5,224 goals and 1,254,614 selected events** across seven competitions. The warehouse uses Wyscout match reports for official scores and a filtered action log for event analysis. It supports full builds and incremental refreshes with Snowflake Streams and Tasks.

Start with three World Cup knockout matches to see how a shootout, extra time and a regular finish affect the result.

| Sample | Match | Goals through extra time | Shootout | Selected events |
| --- | --- | ---: | ---: | ---: |
| [Quarter-final](data/sample/match_01.json) | Russia vs Croatia | 2–2 | 3–4 | 919 |
| [Semi-final](data/sample/match_02.json) | Croatia vs England | 2–1 | — | 876 |
| [Final](data/sample/match_03.json) | France vs Croatia | 4–2 | — | 585 |

## Data and attribution

Wyscout collected the events. Luca Pappalardo and Emanuele Massucco published the [Soccer match event dataset](https://doi.org/10.6084/m9.figshare.c.4415000.v5) on Figshare in 2019. The [authors' repository](https://github.com/jonpappalord/soccer_logs_exploration) identifies the data license as [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See the [data paper](https://doi.org/10.1038/s41597-019-0247-7) for field definitions.

This project joins the source tables, normalizes names and IDs, selects fields and filters events. The sample and generated batches are adaptations. Preserve attribution when sharing them.

| Competition | Season | Matches |
| --- | --- | ---: |
| English, French, Italian and Spanish first divisions | 2017/18 | 380 each |
| German first division | 2017/18 | 306 |
| European Championship | 2016 | 51 |
| World Cup | 2018 | 64 |

The source has 3,251,294 events. To keep the warehouse near 1.2 million rows, [prepare.py](scripts/prepare.py) excludes simple passes and three ground duel subtypes. Shots, fouls, set pieces and aerial duels remain. Avoid possession, overall passing accuracy and total duel metrics on this subset.

## Run the warehouse

Choose **one** input for a fresh build. The sample matches also occur in the full dataset. Mixing them produces duplicate match IDs.

- **Sample** — use the three tracked JSON files in [data/sample](data/sample). They contain 2,380 selected events and 13 goals.
- **All matches** — run the following commands from the repository root with Python 3.10 or later. The [downloader](scripts/download.py) verifies five published checksums and reuses valid local downloads. Preparation produces 43 compressed newline-delimited JSON files under `data/warehouse/`. Downloads and batches are ignored by Git.

```bash
python scripts/download.py
python scripts/prepare.py
```

Use an active Snowflake warehouse and a role that can create the database and its objects. The build replaces tables in `SOCCER`. The internal stage persists. Start with an empty `matches/` prefix and suspend any existing refresh tasks before rebuilding.

1. Run [database setup](sql/01_setup/01_create_database_schema.sql) and [stage setup](sql/01_setup/02_stage_file_format.sql). Pause after creating the stage.
2. Upload one input using SnowSQL. Replace the local path and execute only the matching command.
3. Resume the stage script at `LIST`. Confirm the file names and preview counts.
4. Run the following scripts from left to right, one row at a time.

```sql
-- Sample
PUT file://C:/projects/snowflake_project/data/sample/*.json
    @soccer.land.match_stage/matches/ AUTO_COMPRESS = TRUE;

-- All matches, already compressed
PUT file://C:/projects/snowflake_project/data/warehouse/*.json.gz
    @soccer.land.match_stage/matches/ AUTO_COMPRESS = FALSE;
```

| Layer | Run order |
| --- | --- |
| Raw | [Load and count documents](sql/02_raw/01_raw_layer.sql) |
| Clean | [Matches](sql/03_clean/01_match_clean.sql) → [Players](sql/03_clean/02_player_clean.sql) → [Events](sql/03_clean/03_event_clean.sql) → [Constraints](sql/03_clean/04_clean_constraints.sql) |
| Dimensions | [Calendar](sql/04_consumption/dimensions/01_date_dimension.sql) → [Date load](sql/04_consumption/dimensions/02_date_dim_population.sql) → [Teams and players](sql/04_consumption/dimensions/03_team_player_dimension.sql) → [Competitions](sql/04_consumption/dimensions/04_competition_dimension.sql) → [Event types](sql/04_consumption/dimensions/05_event_type_dimension.sql) → [Venues](sql/04_consumption/dimensions/06_venue_dimension.sql) |
| Facts | [Match table](sql/04_consumption/facts/01_match_fact_ddl.sql) → [Match load](sql/04_consumption/facts/02_match_fact_population.sql) → [Event table and load](sql/04_consumption/facts/03_event_fact.sql) |
| Checks | [General validation](sql/06_validation/01_validate.sql) then either [sample checks](sql/06_validation/02_sample_checks.sql) or [all-match checks](sql/06_validation/03_warehouse_checks.sql). Expect zero rows. |

## Architecture

```mermaid
flowchart LR
    files["Figshare JSON and ZIP"] --> prep["Python preparation"]
    prep --> stage["LAND · Internal stage"]
    stage -->|COPY| raw["RAW · Match documents"]
    raw -->|FLATTEN| clean["CLEAN · Matches, players, events"]
    clean --> dims["Six dimensions"]
    clean --> facts["Match and event facts"]
    dims --> facts
    facts --> analysis["Six analytical queries"]
    raw --> stream["Standard stream"]
    stream --> refresh["Refresh changed matches"]
    refresh --> clean
    facts --> audit["Quality history"]
```

## Data model

```mermaid
erDiagram
    DATE_DIM ||--o{ MATCH_FACT : dates
    COMPETITION_DIM ||--o{ MATCH_FACT : groups
    VENUE_DIM o|--o{ MATCH_FACT : hosts
    TEAM_DIM ||--o{ MATCH_FACT : "home or away"
    MATCH_FACT ||--o{ EVENT_FACT : contains
    TEAM_DIM ||--o{ EVENT_FACT : performs
    PLAYER_DIM o|--o{ EVENT_FACT : performs
    EVENT_TYPE_DIM ||--o{ EVENT_FACT : classifies
    MATCH_FACT {
        int match_id PK
        int date_id FK
        int competition_id FK
        int venue_id FK
        int home_team_id FK
        int away_team_id FK
        int winner_team_id FK
        int home_goals
        int away_goals
    }
    EVENT_FACT {
        int match_id PK, FK
        int event_id PK
        int event_type_id FK
        int team_id FK
        int player_id FK
        string period_code
        float period_seconds
    }
```

- **Match** — Wyscout match ID is stable across files. Kickoff dates use UTC. Goals include extra time and exclude shootout kicks. Shootouts determine the winner when applicable. Draws have a null winner.
- **Player** — the same player can represent multiple sides. The clean roster records membership by match, team and player. The event actor can be unknown. Player ID zero becomes null.
- **Event** — each key pairs a match ID with an event ID. Time is measured from the start of the period. Coordinates describe the starting location. Tags remain an array. Scores come from the match record.
- **Venue** — the lookup uses the reported venue name. Missing venues remain null. Spelling differences can split a venue across keys.

## Analysis

| Query | Interpretation |
| --- | --- |
| [Team performance](sql/05_analytics/01_team_performance.sql) | Manchester City recorded 32 wins and 106 goals in 38 league matches. |
| [Shot leaders](sql/05_analytics/02_shot_leaders.sql) | L. Messi led the selected snapshot with 193 attempts for Barcelona. Shootouts are excluded. |
| [Home advantage](sql/05_analytics/03_home_advantage.sql) | Compare home and away wins in domestic leagues. The World Cup sample returns no rows. |
| [Venue scoring](sql/05_analytics/04_venue_scoring.sql) | Compare average combined goals alongside games played. |
| [Monthly trends](sql/05_analytics/05_monthly_trends.sql) | Measure the change from the previous active month within each competition. |
| [Head to head](sql/05_analytics/06_head_to_head.sql) | Compare teams regardless of which side was designated home. |

## Incremental updates and monitoring

After the baseline build, install [the stream and log tables](sql/07_operations/01_setup.sql), [quality rules](sql/07_operations/02_quality.sql), [the refresh procedure](sql/07_operations/03_refresh.sql) and [serverless tasks](sql/07_operations/04_tasks.sql) in order. Tasks start suspended. See the [operations guide](docs/operations.md) and [monitor queries](sql/07_operations/05_monitor.sql) for rollout and recovery.

The full snapshot has three known warning categories. Seven match winners differ from the source winner field, 22 matches have at least one missing player name and one has an out-of-range event coordinate. The model preserves the original values in raw records and derives winners from the score. The sample has no warnings.
