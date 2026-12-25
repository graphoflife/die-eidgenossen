"""Plays the notes of mood_score.py with real recorded instruments (all CC0) and
writes assets/audio/mood/*.ogg. Fetches the recordings (164 MB) into
.godot/mood_raw if they are missing; that folder can be deleted afterwards.
Plain Python and ffmpeg, about a minute. See docs/ASSETS.md."""
import array
import json
import math
from multiprocessing import Pool
from pathlib import Path
import random
import re
import subprocess
import urllib.parse
import urllib.request

from mood_score import PIECES

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / ".godot" / "mood_raw"
OUTPUT = ROOT / "assets" / "audio" / "mood"
ONLY = []             # only pieces whose name begins with one of these, [] = all
ONLY_MISSING = False  # leave out those that are there already
PROCESSES = 4
RATE = 44100
LOUDNESS = -23.0      # LUFS of every piece: calm next to wind and steps
OGG_QUALITY = 5
ROOM = 0.30           # share of the echo
ROOM_SECONDS = 3.2

SITE = "https://raw.githubusercontent.com/sgossner/"
TREE = "https://api.github.com/repos/sgossner/%s/git/trees/%s?recursive=1"
VCSL = ("VCSL", "c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e")
VSCO = ("VSCO-2-CE", "440300901dfe9275fd84e0b7763af1f8443ae62e")
# name: where it lies, folder, part of the file name, first letters of our files,
# octave shift of the names, loudness, seconds of attack and of dying away, place left-right
INSTRUMENTS = {
	"harp": (VCSL, "Folk Harp", "_v2_", "EWHarp", 1, 1.0, 0.0, 1.6, -0.25),
	"piano": (VCSL, "Kawai - Legacy/Sustains", "_v2_", "GrandPno", 1, 1.0, 0.0, 1.8, 0.08),
	"recorder": (VCSL, "Tenor Recorder/SusVib", "", "TenRecorder", 1, 0.55, 0.05, 0.30, 0.22),
	"psaltery": (VCSL, "Bowed and Plucked/Pluck", "", "BowedPsaltery", 1, 0.7, 0.0, 1.8, 0.35),
	"cello": (VSCO, "Cello Section/susvib", "_v1_1", "susvib", 1, 0.8, 0.45, 1.1, 0.25),
	"violin": (VSCO, "Violin Section/susVib", "_v1", "VlnEns", 1, 0.8, 0.45, 1.1, -0.30),
}
# These recordings die away fast. Lifted so many dB a second, up to so many, they ring on
# as in a hall; the first moment is rounded so that no hammer knocks (seconds).
LIFT = {"piano": (6.0, 17.0, 0.014), "harp": (4.0, 10.0, 0.004), "psaltery": (5.0, 12.0, 0.004)}
HELD = ("recorder", "cello", "violin")   # these stop when the note stops; plucked ones ring on
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def fetch():
	RAW.mkdir(parents=True, exist_ok=True)
	for (repository, state), folder, part, start, *_ in INSTRUMENTS.values():
		if any(RAW.glob(start + "*.wav")):
			continue
		with urllib.request.urlopen(TREE % (repository, state)) as answer:
			wanted = [f["path"] for f in json.load(answer)["tree"]]
		for path in wanted:
			if path.lower().endswith(".wav") and path.rsplit("/", 1)[0].endswith(folder) and part in path:
				target = RAW / path.rsplit("/", 1)[1].replace("#", "s")
				subprocess.run(["curl", "-sfL", "--max-time", "60", "-o", str(target), f"{SITE}{repository}/{state}/{urllib.parse.quote(path)}"], check=True)


def number(name):
	letter, sharp, octave = re.fullmatch(r"([A-G])([#s]?)(-?\d)", name).groups()
	return 12 * (int(octave) + 1) + NAMES[letter] + (1 if sharp else 0)


def hertz(note):
	return 440.0 * 2 ** ((note - 69) / 12)


def decode(path, speed=1.0, channels=2):
	change = f"asetrate={RATE * speed:.3f},aresample={RATE}" if speed != 1.0 else "anull"
	raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-af", f"aresample={RATE},{change}", "-ac", str(channels), "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
	x = array.array("f")
	x.frombytes(raw)
	return x


def start_of(x, channels=2):
	top = max(max(x), -min(x))
	for i, v in enumerate(x):
		if abs(v) > 0.02 * top:
			return max(0, i // channels - RATE // 200)
	return 0


def cents_off(x, hz):
	"""How far a recording is from its name: the strongest tone within half a semitone."""
	begin = start_of(x, 1) + int(0.15 * RATE)
	piece = x[begin:begin + 16384]
	best = (0.0, 0.0)
	soft = [v * (0.5 - 0.5 * math.cos(math.tau * i / len(piece))) for i, v in enumerate(piece)]
	for cents in range(-60, 61, 4):
		step = math.tau * hz * 2 ** (cents / 1200) / RATE
		turn = complex(math.cos(step), -math.sin(step))
		w, total, above = 1 + 0j, 0j, 0j
		for v in soft:
			total += v * w
			above += v * w * w   # the octave above; a deep string has little of its own tone
			w *= turn
		best = max(best, (abs(total) + abs(above), float(cents)))
	return best[1], best[0]


_library = {}
_notes = {}


def library(instrument):
	"""The recordings of an instrument: {note: (file, cents off)}."""
	if instrument not in _library:
		(_, _, _, start, octave, *_) = INSTRUMENTS[instrument]
		found = {}
		for path in sorted(RAW.glob(start + "*.wav")):
			name = re.search(r"_([A-G]s?\d)(?=_|\.)", path.name).group(1)
			found[number(name) + 12 * octave] = path
		_library[instrument] = found
	return _library[instrument]


def tuning(path, note):
	"""Cents off, measured once for every recording."""
	kept = RAW / (path.stem + ".cents")
	if not kept.exists():
		kept.write_text(str(cents_off(decode(path, 1.0, 1), hertz(note))[0]))
	return float(kept.read_text())


def sound(instrument, note):
	"""A note, in tune, evened to the same strength, beginning at once. Stereo."""
	key = (instrument, note)
	if key not in _notes:
		all_of_them = library(instrument)
		near = min(all_of_them, key=lambda n: (abs(n - note), n))
		path = all_of_them[near]
		off = tuning(path, near)
		x = decode(path, 2 ** ((note - near) / 12 - off / 1200))
		x = x[2 * start_of(x):]
		window = x[2 * int(0.02 * RATE):2 * int(1.0 * RATE)]
		level = math.sqrt(sum(v * v for v in window) / max(1, len(window)))
		_notes[key] = (x, 0.1 / max(level, 1e-5))
	return _notes[key]


def events(line):
	at = 0.0
	for word in line.replace("|", " ").split():
		names, beats = word.split(":")
		if names != "r":
			yield at, [number(n) for n in names.split("+")], float(beats)
		at += float(beats)


def play(name):
	piece = PIECES[name]
	rng = random.Random(name)
	beat = 60.0 / piece["bpm"]
	last = max(first + at + beats for _, first, _, line in piece["voices"] for at, _, beats in events(line))
	frames = int((last * beat + piece["tail"]) * RATE)
	left, right = array.array("d", bytes(8 * frames)), array.array("d", bytes(8 * frames))
	for instrument, first, loud, line in piece["voices"]:
		_, _, _, _, _, gain, attack, fade, side = INSTRUMENTS[instrument]
		for at, notes, beats in events(line):
			for order, note in enumerate(notes):
				begin = max(0, int(((first + at) * beat + rng.uniform(0, piece["breath"]) + 0.02 * order) * RATE))
				x, even = sound(instrument, note)
				touch = loud * gain * even * rng.uniform(0.86, 1.06) * (1.06 if (first + at) % 4 == 0 else 1.0) / math.sqrt(len(notes))
				if instrument in HELD:
					keep = beats * beat + 0.12
				else:
					keep = max(beats * beat * 1.6, 3.6)   # left to ring, like with the pedal down
				count = min(int((keep + fade) * RATE), len(x) // 2, frames - begin)
				rise, fall = max(1, int(attack * RATE)), int(min(fade, count / RATE * 0.6) * RATE)
				shape = [touch] * count
				if instrument in LIFT:
					speed, most, rounded = LIFT[instrument]
					rise = int(rounded * RATE)
					grow, top = 10 ** (speed / 20 / RATE), 10 ** (most / 20)
					now = touch
					for i in range(count):
						shape[i] = now
						if now < touch * top:
							now *= grow
				for i in range(min(rise, count)):
					shape[i] *= 0.5 - 0.5 * math.cos(math.pi * i / rise)
				for i in range(fall):
					shape[count - 1 - i] *= (i / fall) ** 1.5
				l, r = math.cos((side + 1) * math.pi / 4) * 1.414, math.sin((side + 1) * math.pi / 4) * 1.414
				end = begin + count
				left[begin:end] = array.array("d", [a + v * s * l for a, v, s in zip(left[begin:end], x[0:2 * count:2], shape)])
				right[begin:end] = array.array("d", [a + v * s * r for a, v, s in zip(right[begin:end], x[1:2 * count:2], shape)])
	return left, right


def room():
	"""An echo out of falling noise, darker the longer it lasts."""
	path = RAW / "room.f32"
	rng = random.Random(1478)
	count = int(ROOM_SECONDS * RATE)
	out = array.array("f", bytes(8 * count))
	for side in range(2):
		kept = 0.0
		for i in range(count):
			t = i / RATE
			soft = 0.25 + 0.6 * min(1.0, t / 1.5)
			kept = soft * kept + (1 - soft) * rng.gauss(0, 1)
			out[2 * i + side] = kept * math.exp(-6.9 * t / ROOM_SECONDS) * min(1.0, t / 0.03)
	strength = math.sqrt(sum(v * v for v in out) / 2)
	path.write_bytes(array.array("f", [v / strength for v in out]).tobytes())
	return path


def write(name):
	left, right = play(name)
	mixed = array.array("f", bytes(8 * len(left)))
	mixed[0::2] = array.array("f", left)
	mixed[1::2] = array.array("f", right)
	dry = RAW / f"dry_{name}.f32"
	dry.write_bytes(mixed.tobytes())
	seconds = len(left) / RATE
	raw = ["-f", "f32le", "-ar", str(RATE), "-ac", "2"]
	chain = (f"[0:a]asplit[a][b];[b][1:a]afir=dry=1:wet=1:irnorm=-1[w];[w]volume={ROOM}[e];[a]volume={1 - 0.4 * ROOM}[d];"
		f"[d][e]amix=inputs=2:normalize=0,highpass=f=32,lowpass=f=11000,afade=t=in:d=0.02,afade=t=out:st={seconds - 3.5}:d=3.5")
	head = ["ffmpeg", "-v", "info", "-y", *raw, "-i", str(dry), *raw, "-i", str(RAW / "room.f32")]
	told = subprocess.run([*head, "-filter_complex", chain + ",ebur128", "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
	loud = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", told)[-1])
	OUTPUT.mkdir(parents=True, exist_ok=True)
	target = OUTPUT / f"{name}.ogg"
	subprocess.run([*head, "-filter_complex", f"{chain},volume={LOUDNESS - loud:.2f}dB,alimiter=limit=0.8:level=0", "-t", f"{seconds:.3f}", "-c:a", "libvorbis", "-q:a", str(OGG_QUALITY), str(target)], capture_output=True, check=True)
	dry.unlink()
	return f"{name}: {seconds:.0f} s, {target.stat().st_size / 1e6:.1f} MB"


if __name__ == "__main__":
	fetch()
	if not (RAW / "room.f32").exists():
		room()
	names = [n for n in PIECES if (not ONLY or n.startswith(tuple(ONLY))) and not (ONLY_MISSING and (OUTPUT / f"{n}.ogg").exists())]
	with Pool(PROCESSES) as pool:
		pool.starmap(tuning, [(path, note) for i in INSTRUMENTS for note, path in library(i).items()])
		for line in pool.imap_unordered(write, names, chunksize=1):
			print(line, flush=True)
