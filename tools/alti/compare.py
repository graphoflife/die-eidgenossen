"""The table for choosing a tolerance: points kept, size, error, for the trial areas.
Run from the project folder: python3 tools/alti/compare.py"""
from compression import zstd
import land_files as lf

TOLERANCES = [0.35, 0.5, 0.75, 1.0]
STEEPEST = [6.0]             # see thin_blocks.py
STEP_SHARE = 0.5             # step of the stored corrections / tolerance
# Blocks of 8 km that hold a trial area, and the measured tiles in them that count (km).
AREAS = {
    "Göscheneralp": (2674, 1162, 2674, 2681, 1162, 1169),
    "Matterhorn": (2613, 1087, 2613, 2619, 1089, 1093),
    "Eiger": (2638, 1154, 2638, 2645, 1155, 1161),
    "Luzern": (2662, 1208, 2664, 2668, 1210, 1214),
    "Napf": (2634, 1202, 2636, 2640, 1204, 1208),
    "Seeland": (2583, 1203, 2585, 2589, 1205, 1209),
}
OUT = lf.GEO + "/compare.rec"


def measure(E, N, inside_km):
    """Per km2: points kept, bytes; mean and worst error; average count in `mean` for triangles."""
    w, e, s, n = inside_km
    sums = {}
    for level, c, r, kept, worst, mean, data in lf.records(OUT):
        step = 1 << level
        if level <= 2 and not (w <= E + c * step and E + (c + 1) * step - 1 <= e and s <= N + 8 - (r + 1) * step and N + 7 - r * step <= n):
            continue
        part = sums.setdefault(level, [0, 0, 0, 0.0, 0.0])
        part[0] += 1
        part[1] += kept
        part[2] += len(zstd.compress(data, 19)) + 12
        part[3] += mean
        part[4] = max(part[4], worst)
    area = lambda level: 4 ** min(level, 3)
    kept = sum(p[1] / p[0] / area(l) for l, p in sums.items())
    size = sum(p[2] / p[0] / area(l) for l, p in sums.items())
    return kept, size, sums[0][3] / sums[0][0], sums[0][4], sums[0][0]


def main():
    lf.build()
    worker = lf.start()
    print("%-13s %5s %5s | %7s %7s %6s %6s | %7s %7s %8s" % ("area", "tol", "steep", "kept %", "B/km2", "mean", "worst", "rtin %", "B/km2", "tri/km2"))
    for name, (E, N, *inside) in AREAS.items():
        for steepest in STEEPEST:
            for tolerance in TOLERANCES:
                row = []
                for method in (0, 1):
                    lf.thin(worker, E, N, tolerance, tolerance * STEP_SHARE, steepest, method, OUT)
                    # Tiles of triangles are 1.024 km wide.
                    row.append(measure(E, N, inside))
                (k, b, m, x, _), (k2, b2, tri, _, _) = row
                print("%-13s %5.2f %5.1f | %7.2f %7.0f %6.2f %6.2f | %7.2f %7.0f %8.0f" % (
                    name, tolerance, steepest, k / 2500, b, m, x, k2 / 2500 / 1.0486, b2 / 1.0486, tri / 1.0486), flush=True)


if __name__ == "__main__":
    main()
