"""Does the game ever hang when somebody presses a button early, or leaves early?

Starts tools/start_test.tscn in windows, with as many cores for the pool as a small and as a usual
computer has, and presses the buttons of the title at several moments. Prints only what fails.
Hangs of this kind never show headless, and rarely on a computer with many cores.
"""
import os
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

POOLS = [4, 8]
# Seconds after the title has come.
MOMENTS = [1, 3, 5, 8, 12]
# Each line is a row of runs in one game; the first is always the first after the start.
BUTTONS = ["lab", "first_lab", "valley", "lucerne", "map", "keys"]
# Leaving the game: each needs a game of its own.
QUIT_AFTER = [0, 1, 3, 6]
QUIT_ON_THE_WAY_AFTER = [2, 5, 6, 7, 8]
QUIT_AFTER_ARRIVING = [0, 2, 5]
# A game that was told to end must be gone after so many seconds.
END_WITHIN = 30
AT_ONCE = 3
# With V-Sync the desktop gives a window nobody sees one picture a second, and no journey arrives.
UNSEEN = ["--disable-vsync", "--max-fps", "60"]
# Put before each command, for example to wait for a free place.
BEFORE: list[str] = []
# What the engine still holds when it is ended in the middle, and a mouse the window did not get.
HARMLESS = ["at exit", "never freed", "NO GRAB"]
LOGS = Path(".godot/start_test")

OVERRIDE = Path("override.cfg")


def play(pool: int, cases: list[str]) -> list[str]:
    """Plays the cases one after the other; after a hang the next game goes on with the rest."""
    failed = []
    while cases:
        log = LOGS / f"{pool}_{cases[0].replace(' ', '_')}.log"
        leaves = cases[0].startswith("quit")
        # With the start of the game, and with waiting for a free place.
        limit = 600 if not leaves else 600 if BEFORE else 60 + END_WITHIN
        with log.open("w") as out:
            environment = os.environ | {"START_TEST": ",".join(cases)}
            game = subprocess.Popen([*BEFORE, "godot", "--audio-driver", "Dummy", *UNSEEN, "--path", ".", "tools/start_test.tscn"],
                                    stdout=out, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, env=environment)
            asked = 0.0
            began = time.time()
            while game.poll() is None:
                time.sleep(0.5)
                if leaves and not asked and "CASE begin" in log.read_text(errors="replace"):
                    wait = float(cases[0].split()[1])
                    asked = time.time() + wait * (2 if "way" in cases[0] else 1) + (60 if "there" in cases[0] else 0)
                if (asked and time.time() > asked + END_WITHIN) or time.time() > began + limit:
                    subprocess.run(["pkill", "-9", "-P", str(game.pid)], check=False) if BEFORE else None
                    game.kill()
                    failed.append(f"pool {pool}, {cases[0]}: does not end, see {log}")
                    break
        text = log.read_text(errors="replace")
        failed += [f"pool {pool}, {line}" for line in sorted(set(text.splitlines())) if "CASE FAIL" in line]
        errors = sorted({line.strip() for line in text.splitlines() if "ERROR" in line and not any(one in line for one in HARMLESS)})
        failed += [f"pool {pool}, from {cases[0]}: {line[:200]}" for line in errors[:6]]
        if leaves:
            if "handle_crash" in text:
                failed.append(f"pool {pool}, {cases[0]}: crashed, see {log}")
            return failed
        done = text.count("CASE ok") + text.count("CASE FAIL")
        if done == 0 or "CASE" not in text:
            failed.append(f"pool {pool}, {cases[0]}: ended by itself, see {log}")
            done += 1
        cases = cases[done:]
    return failed


def main() -> None:
    if OVERRIDE.exists():
        raise SystemExit("There is an override.cfg already.")
    LOGS.mkdir(parents=True, exist_ok=True)
    failed = []
    try:
        for turn, pool in enumerate(POOLS):
            OVERRIDE.write_text(f"[threading]\n\nworker_pool/max_threads={pool}\n")
            rows = []
            for i, button in enumerate(BUTTONS):
                # Another moment comes first each time.
                first = (i + turn * 2) % len(MOMENTS)
                rows.append([f"{button} {t}" for t in MOMENTS[first:] + MOMENTS[:first]])
            rows += [[f"quit {t}"] for t in QUIT_AFTER] + [[f"quit_way {t}"] for t in QUIT_ON_THE_WAY_AFTER] + [[f"quit_there {t}"] for t in QUIT_AFTER_ARRIVING]
            with ThreadPoolExecutor(AT_ONCE) as games:
                for found in games.map(lambda row: play(pool, row), rows):
                    failed += found
                    print("\n".join(found), end="\n" if found else "", flush=True)
    finally:
        OVERRIDE.unlink()
    print(f"start test: {len(failed)} failure(s)")


if __name__ == "__main__":
    main()
