"""Fetches the raw recordings named in tools/recordings.json into RAW, one after
the other, for tools/cut_voices.py. About 154 MB. Only public domain and CC0."""
import hashlib
import json
from pathlib import Path
import subprocess
import time
import urllib.parse

RAW = Path.home() / "Downloads" / "after_the_loot_sounds" / "voices"
SOURCES = Path(__file__).resolve().parent / "recordings.json"
# Only these names; empty = all.
ONLY = []
PAUSE = 2.5     # seconds between two files, not to burden the sites


def address(source):
    name = urllib.parse.quote(source["file"])
    if "archive.org" in source["page"]:
        return source["page"].replace("/details/", "/download/") + "/" + name
    if "wikimedia" in source["page"]:
        name = source["file"].replace(" ", "_")
        code = hashlib.md5(name.encode()).hexdigest()
        return f"https://upload.wikimedia.org/wikipedia/commons/{code[0]}/{code[:2]}/{urllib.parse.quote(name)}"
    return ""


if __name__ == "__main__":
    RAW.mkdir(parents=True, exist_ok=True)
    for label, source in json.loads(SOURCES.read_text()).items():
        path = RAW / f"{label}.{source['file'].rsplit('.', 1)[1].lower()}"
        if path.exists() or (ONLY and label not in ONLY):
            continue
        if not address(source):
            print(f"- {label}: fetch it by hand from {source['page']}")
            continue
        # Only the beginning of long recordings was used.
        part = ["-r", f"0-{int(source['mb'] * 1_000_000) + 60_000}"] if path.suffix == ".mp3" else []
        done = subprocess.run(["curl", "-sfL", "--max-time", "300", *part, "-o", str(path), address(source)]).returncode == 0
        print(f"{label}: {'done' if done else 'failed, see ' + source['page']}")
        time.sleep(PAUSE)
