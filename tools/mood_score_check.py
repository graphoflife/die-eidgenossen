"""Reads mood_score.py like a strict teacher: do the voices of a piece end together,
and where do long notes rub against each other (a semitone or its octaves)?"""
from make_mood_music import HELD, PIECES, events

NAMES = "C C# D D# E F F# G G# A A# B".split()
LONG = 1.0   # beats a rub must last to count


for name, piece in PIECES.items():
	notes = []
	for instrument, first, _, line in piece["voices"]:
		for at, tones, beats in events(line):
			for tone in tones:
				notes.append((first + at, first + at + beats, tone, instrument))
	rubs = []
	for i, (a, b, x, p) in enumerate(notes):
		for c, d, y, q in notes[i + 1:]:
			both = min(b, d) - max(a, c)
			if both >= LONG and (x - y) % 12 in (1, 11):
				rubs.append(f"beat {max(a, c):g}: {NAMES[x % 12]} {p} - {NAMES[y % 12]} {q}")
	print(f"{name}: {max(n[1] for n in notes) * 60 / piece['bpm']:.0f} s, {len(notes)} notes, notes from {min(n[2] for n in notes)} to {max(n[2] for n in notes)}; rubs: {rubs}")
