"""Cuts the wings of birds that fly up out of real recordings (docs/ASSETS.md, "Recordings of
wings") into assets/audio/recorded/life/. Every file is one whole, unbroken piece of a recording:
only its beginning and end are faded softly, the rumble below the wings is taken away and it is
played a little faster or slower. No beats put together, no loops, no noise gate: that sounded
"glitchy" to the user. Godot stores the WAV compressed (QOA) when importing, like all other sounds.
Run with python3 -I."""
import array
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cut_moves  # noqa: E402
from cut_moves import RATE, ROOT, faster, high, original, read, save  # noqa: E402

cut_moves.RAW = [ROOT / ".godot" / "recordings_2025_12_26_wings"]
OUTPUT = ROOT / "assets" / "audio" / "recorded" / "life"
LOUD = -20.0             # loudest tenth of a second, dB

WINGS, LIGHT, GOOSE, PIGEONS = "R21-40b", "lightly_flying", "Goose_wing", "piegionstru"

# file, from, to (seconds in the recording), pitch, fade in, fade out (seconds in the file), lowest frequency
CUTS = {
    "wings_small": [(LIGHT, 32.76, 33.66, 1.0, 0.04, 0.25, 250), (LIGHT, 8.08, 9.25, 1.0, 0.04, 0.35, 250), (WINGS, 12.80, 14.75, 1.6, 0.08, 0.50, 300)],
    "wings_pigeon": [(WINGS, 0.86, 3.15, 1.0, 0.12, 0.90, 120), (WINGS, 18.25, 20.35, 1.0, 0.05, 0.90, 120), (WINGS, 3.95, 5.30, 1.0, 0.05, 0.60, 120)],
    "wings_big": [(WINGS, 8.66, 10.85, 0.78, 0.05, 1.20, 80), (WINGS, 12.80, 15.00, 0.80, 0.14, 1.40, 80)],
    "wings_water": [(GOOSE, 0.28, 2.35, 1.0, 0.05, 1.20, 90), (GOOSE, 2.22, 4.00, 1.0, 0.10, 0.90, 90)],
    "wings_small_flock": [(LIGHT, 44.40, 46.68, 1.0, 0.10, 0.60, 250), (PIGEONS, 101.98, 104.30, 1.35, 0.08, 1.20, 350), (PIGEONS, 46.03, 49.00, 1.35, 0.12, 1.40, 350)],
    "wings_pigeon_flock": [(PIGEONS, 71.00, 74.60, 1.0, 0.08, 2.40, 200), (PIGEONS, 101.98, 104.20, 1.0, 0.08, 1.60, 200), (PIGEONS, 46.00, 48.90, 1.0, 0.12, 1.70, 200)],
}


def take(raw, start, end, pitch, fade_in, fade_out, bottom):
    x = faster(raw[int(start * RATE):int(end * RATE)], pitch)
    x = high(high(x, bottom, 0.6), bottom, 0.6)
    n, rise, fall = len(x), int(fade_in * RATE), int(fade_out * RATE)
    return array.array("d", [v * math.sin(min(1.0, i / rise) * math.pi / 2) ** 2 * math.cos(max(0.0, (i - n + 1 + fall) / fall) * math.pi / 2) ** 2 for i, v in enumerate(x)])


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    files = {}
    for name, cuts in CUTS.items():
        for i, (file, *rest) in enumerate(cuts):
            if file not in files:
                files[file] = read(original(file))
            save(f"{name}_{i + 1}", take(files[file], *rest), LOUD, OUTPUT)
        print(name, flush=True)
