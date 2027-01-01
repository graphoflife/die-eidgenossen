"""Downloads swissALTI3D (swisstopo), 2 m, for the whole of Switzerland: one GeoTIFF
per km2, the newest year of each. Can be stopped at any time and goes on where it was.

    nice -n 19 ionice -c 3 python3 -I tools/alti/fetch_heights.py

1. the TRIAL areas  2. the list of all tiles  3. a sample of sizes  4. everything else,
the Alps around the places of the game first. Every file is checked against the SHA-256
of the list. Terms: free use, change and sale with credit "(c)swisstopo"."""
import hashlib
import json
import os
import re
import shutil
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.expanduser("~/Documents/CodingProjects/swisstopo_data/swissalti3d_2m")
AGENT = "land-data-reader/1.0"
CONNECTIONS = 4
PAUSE = 0.15                          # seconds after each request of one connection
FREE_AT_LEAST = 25_000_000_000        # stops when the disk has less
TOTAL_AT_MOST = 55_000_000_000        # stops when the whole country would need more
SAMPLE = 600                          # tiles whose size is asked before the big run
SMALLEST, BIGGEST = 1_000, 6_000_000  # bytes of one tile
SERVER = "https://data.geo.admin.ch/"
LIST = SERVER + "api/stac/v0.9/collections/ch.swisstopo.swissalti3d/items"
# First and last km east, first and last km north (LV95 / 1000).
TRIAL = [
    (2674, 2681, 1162, 1169),         # Goescheneralp
    (2613, 2620, 1088, 1094),         # Matterhorn
    (2638, 2645, 1155, 1161),         # Eiger, Lauberhorn
    (2664, 2668, 1210, 1214),         # Lucerne
    (2636, 2640, 1204, 1208),         # Napf
    (2585, 2589, 1205, 1209),         # Seeland
]
# Then by distance from these places: Entlebuch, Lucerne, Lauberhorn, Goeschenen, Ranft, Goldau.
PLACES = [(2647, 1199), (2666, 1211), (2639, 1158), (2682, 1167), (2664, 1190), (2684, 1211)]

NAME = re.compile(r"swissalti3d_(\d{4})_(\d{4})-(\d{4})$")
TILES = os.path.join(ROOT, "tiles")
INDEX = os.path.join(ROOT, "list.json")


def ask(url, most, method="GET"):
    """Body and headers; waits and tries again when the server is busy."""
    for attempt in range(8):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": AGENT}, method=method)
            with urllib.request.urlopen(request, timeout=60) as answer:
                body = answer.read(most + 1)
                headers = answer.headers
            time.sleep(PAUSE)
            if len(body) > most:
                raise ValueError("answer too long: " + url)
            return body, headers
        except urllib.error.HTTPError as error:
            if error.code not in (429, 500, 502, 503, 504):
                raise
            wait = error.headers.get("Retry-After") or ""
            time.sleep(int(wait) if wait.isdigit() else 15 * 2 ** attempt)
        except OSError:
            time.sleep(5 * 2 ** attempt)
    raise RuntimeError("no answer: " + url)


def to_wgs84(east, north):
    """Approximate formulas of swisstopo, good to about a metre."""
    y, x = (east - 2600000) / 1e6, (north - 1200000) / 1e6
    lon = 2.6779094 + 4.728982 * y + 0.791484 * y * x + 0.1306 * y * x * x - 0.0436 * y ** 3
    lat = 16.9023892 + 3.238272 * x - 0.270978 * y * y - 0.002528 * x * x - 0.0447 * y * y * x - 0.0140 * x ** 3
    return lon * 100 / 36, lat * 100 / 36


def read_list(url, found):
    """Goes through the pages from url on. found: {"east_north": [year, sha256]}."""
    pages = 0
    while url:
        page = json.loads(ask(url, 30_000_000)[0])
        for item in page["features"]:
            match = NAME.match(item["id"])
            if not match:
                continue
            year, e, n = match.groups()
            asset = item["assets"].get("swissalti3d_%s_%s-%s_2_2056_5728.tif" % (year, e, n))
            key = "%s_%s" % (e, n)
            if asset and int(year) > found.get(key, [0])[0]:
                found[key] = [int(year), asset.get("checksum:multihash", "")[4:].lower()]
        url = next((l["href"] for l in page["links"] if l["rel"] == "next"), None)
        if url and not url.startswith(LIST):
            raise ValueError("strange next page: " + url)
        pages += 1
        if pages % 50 == 0:
            print("list: %d pages, %d tiles" % (pages, len(found)), flush=True)
    return found


def address(key, year):
    e, n = key.split("_")
    name = "swissalti3d_%d_%s-%s" % (year, e, n)
    return "%sch.swisstopo.swissalti3d/%s/%s_2_2056_5728.tif" % (SERVER, name, name)


def path_of(key):
    e, n = key.split("_")
    return os.path.join(TILES, e, "%s_%s.tif" % (e, n))


def fetch(key, year, sha):
    """Size of the file, 0 if it was there."""
    path = path_of(key)
    if os.path.exists(path):
        return 0
    if shutil.disk_usage(ROOT).free < FREE_AT_LEAST:
        raise SystemExit("less than %d GB free: stopped" % (FREE_AT_LEAST / 1e9))
    for attempt in range(3):
        body, headers = ask(address(key, year), BIGGEST)
        length = int(headers.get("Content-Length") or len(body))
        good = SMALLEST < len(body) == length and body[:4] in (b"II*\0", b"MM\0*", b"II+\0", b"MM\0+")
        if good and (not sha or hashlib.sha256(body).hexdigest() == sha):
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path + ".part", "wb") as file:
                file.write(body)
            os.replace(path + ".part", path)
            return len(body)
    raise ValueError("does not fit its checksum")


def fetch_all(keys, tiles, say_every=500):
    began, done, new, bad = time.time(), 0, 0, []

    def one(key):
        try:
            return fetch(key, *tiles[key])
        except (ValueError, RuntimeError, urllib.error.HTTPError) as error:
            return "%s: %s" % (key, error)

    with ThreadPoolExecutor(CONNECTIONS) as pool:
        for start in range(0, len(keys), say_every):
            for size in pool.map(one, keys[start:start + say_every]):
                if isinstance(size, str):
                    bad.append(size)
                else:
                    new += size
                done += 1
            print("%s %d of %d tiles, %.2f GB new, %.0f min, %d bad" % (
                time.strftime("%H:%M"), done, len(keys), new / 1e9, (time.time() - began) / 60, len(bad)), flush=True)
    for line in bad:
        print("BAD", line, flush=True)


def far_from_places(key):
    e, n = map(int, key.split("_"))
    return min((e - a) ** 2 + (n - b) ** 2 for a, b in PLACES)


def main():
    os.makedirs(TILES, exist_ok=True)
    trial = {}
    if not os.path.exists(INDEX):
        for west, east, south, north in TRIAL:
            a, b = to_wgs84(west * 1000 + 300, south * 1000 + 300), to_wgs84(east * 1000 + 700, north * 1000 + 700)
            read_list("%s?limit=100&bbox=%.5f,%.5f,%.5f,%.5f" % (LIST, *a, *b), trial)
        print("trial areas: %d tiles" % len(trial), flush=True)
        fetch_all(sorted(trial), trial)
        tiles = read_list(LIST + "?limit=100", {})
        with open(INDEX + ".part", "w") as file:
            json.dump(tiles, file, indent=0, sort_keys=True)
        os.replace(INDEX + ".part", INDEX)
        with open(os.path.join(ROOT, "checksums.sha256"), "w") as file:
            for key in sorted(tiles):
                file.write("%s  tiles/%s/%s.tif\n" % (tiles[key][1], key[:4], key))
    with open(INDEX) as file:
        tiles = json.load(file)
    keys = sorted(tiles, key=lambda k: (far_from_places(k), k))
    missing = [k for k in keys if not os.path.exists(path_of(k))]
    print("whole country: %d tiles, %d missing" % (len(keys), len(missing)), flush=True)
    if len(missing) > SAMPLE:
        some = sorted(keys)[::len(keys) // SAMPLE]
        with ThreadPoolExecutor(CONNECTIONS) as pool:
            sizes = list(pool.map(lambda k: int(ask(address(k, tiles[k][0]), 0, "HEAD")[1]["Content-Length"]), some))
        total = sum(sizes) / len(sizes) * len(keys)
        print("size of the whole country, from %d tiles: %.1f GB" % (len(sizes), total / 1e9), flush=True)
        if total > TOTAL_AT_MOST:
            sys.exit("more than allowed: stopped, ask first")
    fetch_all(missing, tiles)
    print("finished", flush=True)


if __name__ == "__main__":
    main()
