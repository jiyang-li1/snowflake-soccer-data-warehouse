"""Download pinned Wyscout releases from Figshare and verify publisher checksums."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import md5
from pathlib import Path
from urllib.request import urlopen

SOURCE = Path(__file__).resolve().parents[1] / "data" / "source"
FILES = {
    "matches.zip": (14464622, "51d80beb17480919f69a53a0152c2d71"),
    "events.zip": (14464685, "7c20e8647e7eda58d7838a0c7b1ec6ab"),
    "players.json": (15073721, "f28ddf6326281efeda6488b2169f5609"),
    "teams.json": (15073697, "1381ff9449f21105090729cf0e086b5b"),
    "competitions.json": (15073685, "3dc210a4805dda5337b0ff9f7eaa407a"),
}


def fetch(name):
    file_id, checksum = FILES[name]
    target = SOURCE / name
    if target.exists() and md5(target.read_bytes()).hexdigest() == checksum:
        return
    for base in ("https://ndownloader.figshare.com/files/", "https://api.figshare.com/v2/file/download/"):
        url = base + str(file_id)
        try:
            with urlopen(url, timeout=120) as response:
                data = response.read()
            if md5(data).hexdigest() != checksum:
                raise ValueError("Checksum mismatch")
            target.write_bytes(data)
            print(name, len(data), flush=True)
            return
        except (OSError, ValueError) as err:
            print(name, err, flush=True)
    raise RuntimeError(f"Download failed for {name}")


if __name__ == "__main__":
    SOURCE.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(fetch, FILES))
