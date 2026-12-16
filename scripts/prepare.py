"""Build Snowflake-ready Wyscout match documents with Python 3.10+."""
import collections
import gzip
import json
import zipfile
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
SOURCE = DATA / "source"
SAMPLES = {2058012: 1, 2058015: 2, 2058017: 3}
# Preserve all shots, fouls, set pieces and aerial duels in a compact event feed.
OMIT = {"Simple pass", "Ground attacking duel", "Ground defending duel", "Ground loose ball duel"}


def lookup(name, field):
    rows = json.loads((SOURCE / (name + ".json")).read_bytes())
    return {row["wyId"]: row[field] for row in rows}


def build():
    teams = lookup("teams", "name")
    players = lookup("players", "shortName")
    competitions = lookup("competitions", "name")
    out = DATA / "warehouse"
    out.mkdir(exist_ok=True)
    (DATA / "sample").mkdir(exist_ok=True)
    totals = collections.Counter()
    seen = set()
    with zipfile.ZipFile(SOURCE / "matches.zip") as matches, zipfile.ZipFile(SOURCE / "events.zip") as events:
        for path in sorted(matches.namelist()):
            grouped = collections.defaultdict(list)
            source = json.loads(events.read(path.replace("matches_", "events_")))
            totals["source_events"] += len(source)
            for e in source:
                if e["subEventName"] in OMIT:
                    continue
                pos = e["positions"][0] if e["positions"] else {}
                grouped[e["matchId"]].append({
                    "id": e["id"], "type_id": e["eventId"], "type_name": e["eventName"],
                    "detail": e["subEventName"], "period": e["matchPeriod"],
                    "seconds": e["eventSec"], "team_id": e["teamId"],
                    "player_id": e["playerId"] or None, "x": pos.get("x"), "y": pos.get("y"),
                    "tags": [tag["id"] for tag in e["tags"]],
                })
            del source
            rows = sorted(json.loads(matches.read(path)), key=lambda m: m["wyId"])
            for start in range(0, len(rows), 50):
                filename = out / f"{Path(path).stem}_{start:03d}.json.gz"
                with gzip.open(filename, "wt", encoding="utf-8", newline="\n") as batch:
                    for m in rows[start:start+50]:
                        key = m["wyId"]
                        actions = grouped.pop(key)
                        assert key not in seen and len(actions) == len({e["id"] for e in actions})
                        seen.add(key)
                        sides = {}
                        roster = set()
                        for t in m["teamsData"].values():
                            team = t["teamId"]
                            sides[t["side"]] = {
                                "id": team, "name": teams[team],
                                "goals": t["score"] if m["duration"] == "Regular" else t["scoreET"],
                                "shootout": t["scoreP"] if m["duration"] == "Penalties" else None,
                            }
                            for group in ("lineup", "bench"):
                                for person in t.get("formation", {}).get(group, []):
                                    if person["playerId"]:
                                        roster.add((team, person["playerId"]))
                        for e in actions:
                            if e["player_id"]:
                                roster.add((e["team_id"], e["player_id"]))
                        home, away = sides["home"], sides["away"]
                        result = "shootout" if m["duration"] == "Penalties" else "goals"
                        diff = home[result] - away[result]
                        winner = home["id"] if diff > 0 else away["id"] if diff < 0 else None
                        totals["winner_disagreements"] += (m["winner"] or None) != winner
                        totals["events"] += len(actions)
                        totals["unknown_actor"] += sum(e["player_id"] is None for e in actions)
                        totals["unknown_team"] += sum(e["team_id"] not in (home["id"], away["id"]) for e in actions)
                        totals["missing_player_name"] += sum(pid not in players for _, pid in roster)
                        doc = {
                            "match_id": key, "kickoff_utc": m["dateutc"],
                            "competition_id": m["competitionId"], "competition": competitions[m["competitionId"]],
                            "season_id": m["seasonId"], "venue": m["venue"] or None,
                            "referee_id": next((r["refereeId"] for r in m["referees"] if r["role"] == "referee"), None),
                            "duration": m["duration"], **sides, "source_winner": m["winner"] or None,
                            "players": [{"team_id": tid, "player_id": pid, "name": players.get(pid)}
                                        for tid, pid in sorted(roster)],
                            "events": actions,
                        }
                        batch.write(json.dumps(doc, ensure_ascii=False, separators=(",", ":")) + "\n")
                        if key in SAMPLES:
                            sample = DATA / "sample" / f"match_{SAMPLES[key]:02d}.json"
                            sample.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
                            print(key, len(actions), len(roster), flush=True)
            assert not grouped
            print(path, len(rows), totals, flush=True)
    assert len(seen) == 1941 and SAMPLES.keys() <= seen
    print("Matches:", len(seen), totals)


if __name__ == "__main__":
    build()
