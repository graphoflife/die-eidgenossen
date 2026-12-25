"""The notes of the background music, composed for this game. Read by
make_mood_music.py. One idea holds everything together: three notes that rise,
A D E, one for each of the three men of the oath. The raised fourth, which an
alphorn has by nature, gives the major pieces their colour.

A line of notes: name:beats, several at once with +, r = rest, | only for the eye.
A voice: instrument, first beat, loudness 0-1, line."""

# Every piece: beats per minute, how freely the time breathes (seconds), voices.
# Chords as they lie under the hands, from the bottom up.
CHORDS = {
	"D": "D3 A3 D4 F#4", "D/F#": "F#2 A3 D4 F#4", "G": "G2 D3 B3 D4", "A": "A2 E3 C#4 E4", "Bm": "B2 F#3 B3 D4", "Em": "E2 B2 G3 B3",
	"F#m": "F#2 C#3 A3 C#4", "Dm": "D3 A3 D4 F4", "C": "C3 G3 C4 E4", "F": "F2 C3 A3 C4", "Am": "A2 E3 A3 C4", "E": "E2 B2 G#3 B3", "Bb": "A#2 F3 A#3 D4",
	"Cmaj7": "C3 G3 B3 E4", "A7": "A2 G3 C#4 E4", "Dm7": "D3 F3 A3 C4", "G7": "G2 F3 B3 D4", "Fmaj7": "F2 E3 A3 C4", "Em7": "E2 D3 G3 B3", "Am7": "A2 E3 G3 C4", "D7": "D3 F#3 C4 D4",
}


def spread(names, pattern):
	"""One pattern for every chord: numbers are the tones of the chord from below, as 1:.5 3+4:1."""
	bars = []
	for name in names.split():
		tones = CHORDS[name].split()
		bars.append(" ".join(("+".join(tones[int(n) - 1] for n in word.split(":")[0].split("+")) if word[0] != "r" else "r") + ":" + word.split(":")[1] for word in pattern.split()))
	return " | ".join(bars)


ROCKING = "1:.5 2:.5 3:.5 4:.5 3:1 2:1"        # four beats
TURNING = "1:1 2:.5 3:.5 4:1"                  # three beats
SKIPPING = "1:.5 3:.5 4:.5 2:.5 3:.5 4:.5"     # three beats, two swings

# The title: a clear morning, somebody sets out in a good mood.
TITLE_A = "A4:1 D5:1 E5:2 | F#5:1.5 E5:.5 D5:2 | B4:1 D5:1 E5:1 D5:1 | A4:4 | G4:1 B4:1 D5:2 | C#5:1.5 B4:.5 A4:2 | B4:1 G4:1 E4:1 G4:1 | A4:4"
TITLE_A2 = "A4:1 D5:1 E5:2 | F#5:1.5 E5:.5 D5:2 | B4:1 D5:1 E5:1 D5:1 | A4:4 | G4:1 B4:1 D5:2 | F#5:1.5 E5:.5 C#5:2 | B4:1 C#5:1 E5:1 C#5:1 | D5:4"
TITLE_B = "B4:1 D5:1 F#5:2 | E5:3 C#5:1 | D5:1 F#5:1 A5:2 | F#5:4 | G5:1 F#5:1 D5:2 | E5:1 C#5:1 A4:2 | B4:1 D5:1 E5:2 | A4:4"
TITLE_CHORDS = "D Bm G D/F# G A Em A"
TITLE_CHORDS_2 = "D Bm G D/F# G F#m A D"
TITLE_CHORDS_B = "G A Bm F#m G A Em A"

VILLAGE_A = "C5:1 A4:.5 C5:1 D5:.5 | F5:1 D5:.5 C5:1.5 | B4:1 C5:.5 D5:1 B4:.5 | C5:3 | A4:1 C5:.5 D5:1 C5:.5 | A4:1 G4:.5 F4:1 A4:.5 | G4:1 C5:.5 G4:1 E4:.5 | F4:3"
VILLAGE_B = "D5:1 E5:.5 F5:1 E5:.5 | D5:1.5 A4:1.5 | C5:1 D5:.5 E5:1 D5:.5 | C5:1.5 G4:1.5 | A4:1 B4:.5 C5:1 A4:.5 | G4:1.5 E4:1.5 | F4:1 A4:.5 G4:1 E4:.5 | F4:3"
VILLAGE_CHORDS = "F Dm G C F Dm C F"
VILLAGE_CHORDS_B = "Dm Dm C C F C Dm F"

INN_A = "G4:.5 A4:.5 B4:1 D5:1 | B4:2 D5:1 | C5:1 A4:1 F#4:1 | A4:3 | F#4:.5 G4:.5 A4:1 C5:1 | A4:2 C5:1 | B4:1 A4:1 F#4:1 | G4:3"
INN_B = "E5:1.5 D5:.5 C5:1 | D5:1.5 C5:.5 B4:1 | A4:1 C5:1 F#5:1 | G5:3 | E5:1.5 D5:.5 C5:1 | B4:1 D5:1 G4:1 | A4:1 B4:.5 A4:.5 F#4:1 | G4:3"

PROMENADE_A = "E5:2 D5:1 | C#5:2 E5:1 | F5:2 A4:1 | B4:3 | D5:2 C5:1 | B4:2 D5:1 | C5:1 B4:1 A4:1 | G4:3"
PROMENADE_B = "E5:2 D5:1 | C#5:2 E5:1 | F5:1 E5:1 D5:1 | B4:3 | A4:1 C5:1 E5:1 | G4:1 B4:1 D5:1 | F5:1 D5:1 B4:1 | C5:3"

TOWN_A = "B4:1 D5:1.5 B4:.5 | A4:2 F#4:1 | G4:1 B4:1 E5:1 | C5:1 B4:.5 C5:.5 G4:1 | D5:2 B4:1 | C5:1 E5:1 G5:1 | E5:1 C5:1 A4:1 | A4:2 r:1"
TOWN_A2 = "B4:1 D5:1.5 B4:.5 | A4:2 F#4:1 | G4:1 B4:1 E5:1 | C5:1 B4:.5 C5:.5 G4:1 | D5:1 G5:1.5 F#5:.5 | E5:2 C5:1 | B4:1 A4:1.5 F#4:.5 | G4:3"
TOWN_B = "E5:2 D5:1 | B4:2 F#4:1 | G4:1 A4:1 C5:1 | B4:3 | C5:1 B4:1 A4:1 | G4:2 E4:1 | F4:1 A4:1 C5:1 | D5:2 r:1"
TOWN_HARP_A = ("G2:1 D3:.5 G3:.5 B3:1 | F#2:1 D3:.5 A3:.5 D4:1 | E2:1 B2:.5 G3:.5 B3:1 | C3:1 G3:.5 C4:.5 E4:1 | "
	"B2:1 G3:.5 B3:.5 D4:1 | C3:1 G3:.5 C4:.5 E4:1 | A2:1 E3:.5 A3:.5 C4:1 | D3:1 A3:.5 D4:.5 F#4:1")
TOWN_HARP_A2 = ("G2:1 D3:.5 G3:.5 B3:1 | F#2:1 D3:.5 A3:.5 D4:1 | E2:1 B2:.5 G3:.5 B3:1 | C3:1 G3:.5 C4:.5 E4:1 | "
	"B2:1 G3:.5 B3:.5 D4:1 | C3:1 G3:.5 C4:.5 E4:1 | D3:1 A3:.5 C4:.5 F#4:1 | G2:1 D3:.5 G3:.5 B3:1")
TOWN_HARP_B = ("E2:1 B2:.5 E3:.5 G3:1 | B2:1 F#3:.5 B3:.5 D4:1 | C3:1 G3:.5 C4:.5 E4:1 | G2:1 D3:.5 G3:.5 B3:1 | "
	"A2:1 E3:.5 A3:.5 C4:1 | E2:1 B2:.5 E3:.5 G3:1 | F2:1 C3:.5 F3:.5 A3:1 | D3:1 A3:.5 D4:.5 F#4:1")
TOWN_LOW_A = "G2:3 | F#2:3 | E2:3 | C3:3 | B2:3 | C3:3 | A2:3 | D3:3"
TOWN_LOW_A2 = "G2:3 | F#2:3 | E2:3 | C3:3 | B2:3 | C3:3 | D3:3 | G2:3"
TOWN_LOW_B = "E2:3 | B2:3 | C3:3 | G2:3 | A2:3 | E2:3 | F2:3 | D3:3"
TOWN_HIGH_A2 = "D4+B4:3 | D4+A4:3 | B3+G4:3 | E4+G4:3 | D4+G4:3 | E4+G4:3 | D4+A4:3 | B3+G4:3"
TOWN_HIGH_B = "B3+G4:3 | D4+F#4:3 | E4+G4:3 | D4+G4:3 | C4+E4:3 | B3+E4:3 | A3+F4:3 | A3+F#4:3"

PIECES = {
	"title": {"bpm": 78, "breath": 0.020, "tail": 6.0, "voices": [
		("harp", 0, .46, spread("D G D G", ROCKING)),
		("harp", 16, .46, spread(TITLE_CHORDS, ROCKING)), ("piano", 16, .56, TITLE_A),
		("harp", 48, .46, spread(TITLE_CHORDS_2, ROCKING)), ("recorder", 48, .46, TITLE_A2),
		("cello", 48, .24, spread(TITLE_CHORDS_2, "1:4")), ("violin", 48, .15, spread(TITLE_CHORDS_2, "3+4:4")),
		("harp", 80, .44, spread(TITLE_CHORDS_B, ROCKING)), ("violin", 80, .40, TITLE_B),
		("cello", 80, .28, spread(TITLE_CHORDS_B, "1+2:4")), ("piano", 80, .30, spread(TITLE_CHORDS_B, "r:2 3+4:2")),
		("harp", 112, .46, spread(TITLE_CHORDS_2, ROCKING)), ("piano", 112, .52, TITLE_A2), ("recorder", 128, .34, "D5:4 | C#5:4 | E5:4 | D5:4"),
		("cello", 112, .24, spread(TITLE_CHORDS_2, "1:4")),
		("harp", 144, .40, spread("G D G", ROCKING) + " | D3+A3+D4:4"), ("psaltery", 144, .22, "B4:2 D5:2 | A4:4 | B4:2 E5:2 | D5:4"),
	]},
	# Morning in the town: a slow turning three-time, harp and recorder.
	"lucerne_day": {"bpm": 84, "breath": 0.018, "tail": 5.0, "voices": [
		("harp", 0, .50, "G2:1 D3:.5 G3:.5 B3:1 | C3:1 G3:.5 C4:.5 E4:1 | G2:1 D3:.5 G3:.5 B3:1 | D3:1 A3:.5 D4:.5 F#4:1"),
		("harp", 12, .50, TOWN_HARP_A), ("recorder", 12, .52, TOWN_A),
		("harp", 36, .50, TOWN_HARP_A2), ("recorder", 36, .56, TOWN_A2),
		("cello", 36, .30, TOWN_LOW_A2), ("violin", 36, .20, TOWN_HIGH_A2),
		("harp", 60, .46, TOWN_HARP_B), ("piano", 60, .46, TOWN_B), ("cello", 60, .32, TOWN_LOW_B), ("violin", 60, .18, TOWN_HIGH_B),
		("harp", 84, .48, TOWN_HARP_A), ("psaltery", 84, .34, "B4:3 | r:3 | G4:1 B4:2 | r:3 | D5:3 | r:3 | E5:1 C5:2 | r:3"),
		("harp", 108, .50, TOWN_HARP_A2), ("recorder", 108, .52, TOWN_A2), ("cello", 108, .30, TOWN_LOW_A2), ("violin", 108, .18, TOWN_HIGH_A2),
		("harp", 132, .40, "C3:1 G3:.5 C4:.5 E4:1 | G2:1 D3:.5 G3:.5 B3:1 | C3:1 G3:.5 C4:.5 E4:1 | G2+D3+B3:3"),
	]},
	# The same town after dark: the melody remembered slowly, with holes in it.
	"lucerne_night": {"bpm": 60, "breath": 0.035, "tail": 7.0, "voices": [
		("harp", 0, .36, "G2:1 D3:1 B3:1 | r:3 | C3:1 G3:1 E4:1 | r:3"),
		("piano", 12, .40, "B4:1 D5:2 | A4:3 | G4:1 B4:1 E5:1 | C5:3 | D5:3 | r:3 | E5:1 C5:1 A4:1 | A4:3"),
		("harp", 12, .34, "G2:1 D3:1 G3:1 | F#2:1 D3:1 A3:1 | E2:1 B2:1 G3:1 | C3:1 G3:1 C4:1 | B2:1 G3:1 B3:1 | C3:1 G3:1 C4:1 | A2:1 E3:1 A3:1 | D3:1 A3:1 D4:1"),
		("cello", 36, .24, TOWN_LOW_B),
		("piano", 36, .38, "E5:3 | B4:2 F#4:1 | G4:3 | B4:3 | C5:1 B4:1 A4:1 | G4:3 | F4:1 A4:1 C5:1 | D5:3"),
		("harp", 60, .34, "G2:1 D3:1 G3:1 | r:3 | C3:1 G3:1 E4:1 | r:3 | G2+D3+B3:3"),
		("piano", 63, .32, "B4:1 D5:2 | r:3 | G4:1 A4:1 B4:1"),
	]},
	# Out of doors: short thoughts with long silence between them.
	"nature_day_1": {"bpm": 58, "breath": 0.045, "tail": 6.0, "voices": [
		("piano", 0, .46, "r:1 A4:.5 D5:.5 E5:3 | r:.5 F#5:.5 E5:.5 A4:2.5 | r:1 B4:.5 D5:.5 G#5:1 A5:3"),
		("piano", 0, .34, "D3:1 A3:4 | B2:1 F#3:3 | E3:1 B3:1 A2:4"),
	]},
	"nature_day_2": {"bpm": 54, "breath": 0.045, "tail": 6.0, "voices": [
		("piano", 0, .44, "G4:.5 D5:.5 B4:3 | r:1 A4:.5 B4:.5 E5:3 | r:1 D5:.5 C#5:.5 D5:4"),
		("harp", 0, .32, "G2:1 D3:3 | E3:1 B3:4 | G2:1 D3:1 A3:3"),
	]},
	"nature_day_3": {"bpm": 62, "breath": 0.040, "tail": 6.0, "voices": [
		("harp", 0, .44, "D3:.5 A3:.5 D4:.5 E4:.5 A4:2 | r:1 D3:.5 A3:.5 D4:.5 F#4:.5 B4:3"),
		("recorder", 4, .30, "r:1 A4:1 D5:1 E5:3 | r:2 F#5:1 E5:1 D5:3"),
		("cello", 4, .20, "D3+A3:4 | G2+D3:5 | D3+A3:4"),
	]},
	"nature_day_4": {"bpm": 52, "breath": 0.050, "tail": 6.0, "voices": [
		("piano", 0, .40, "E5:1 B4:3 | r:.5 C#5:.5 E5:.5 A5:3 | r:1 F#5:.5 E5:.5 B4:4"),
		("piano", 0, .30, "A2:1 E3:3 | F#2:1 C#3:3.5 | D3:1 A3:5"),
	]},
	"nature_day_5": {"bpm": 56, "breath": 0.045, "tail": 6.0, "voices": [
		("piano", 0, .42, "D4+A4:3 | r:1 E4+B4:3 | r:1 F#4+D5:2 E4+C#5:2 | D4+A4:4"),
		("violin", 7, .14, "A4:4 | F#4:4"),
		("piano", 0, .28, "D2:4 | G2:4 | B2:2 A2:2 | D2:4"),
	]},
	"nature_day_6": {"bpm": 60, "breath": 0.045, "tail": 6.0, "voices": [
		("psaltery", 0, .28, "A4:1 D5:1 E5:3 | r:4 | A4:1 D5:1 G5:1 F#5:3"),
		("piano", 0, .32, "r:2 D3+A3:4 | G2+D3:1 B4:.5 A4:.5 F#4:3 | r:1 D3+A3:4"),
	]},
	"nature_night_1": {"bpm": 48, "breath": 0.055, "tail": 7.0, "voices": [
		("piano", 0, .34, "r:1 A3:1 D4:1 E4:4 | r:1 F4:1 E4:1 A3:4"),
		("cello", 0, .20, "D2+A2:5 | r:2 D2+A2:5"),
	]},
	"nature_night_2": {"bpm": 50, "breath": 0.055, "tail": 7.0, "voices": [
		("harp", 0, .34, "D3:.5 A3:.5 E4:3 | r:2 C3:.5 G3:.5 D4:3 | r:2 D3:.5 A3:.5 F4:1 E4:3"),
	]},
	"nature_night_3": {"bpm": 48, "breath": 0.055, "tail": 7.0, "voices": [
		("piano", 0, .32, "E5:1 D5:1 A4:4 | r:1 C5:1 B4:1 G4:4"),
		("piano", 0, .26, "D3+A3:6 | r:1 G2+D3:5"),
	]},
	"nature_night_4": {"bpm": 46, "breath": 0.055, "tail": 7.0, "voices": [
		("cello", 0, .22, "A2+E3:5 | G2+D3:5 | A2+E3:5"),
		("piano", 2, .32, "A4:1 E5:4 | r:1 D5:1 B4:3 | r:1 C5:1 A4:4"),
	]},

	# A village in the valley: a small skipping step, sun on the orchard.
	"village": {"bpm": 80, "breath": 0.016, "tail": 5.0, "voices": [
		("harp", 0, .46, spread("F C", SKIPPING)),
		("harp", 6, .46, spread(VILLAGE_CHORDS, SKIPPING)), ("recorder", 6, .50, VILLAGE_A),
		("harp", 30, .46, spread(VILLAGE_CHORDS, SKIPPING)), ("psaltery", 30, .36, VILLAGE_A), ("cello", 30, .24, spread(VILLAGE_CHORDS, "1:3")),
		("harp", 54, .42, spread(VILLAGE_CHORDS_B, SKIPPING)), ("piano", 54, .46, VILLAGE_B), ("cello", 54, .26, spread(VILLAGE_CHORDS_B, "1:3")), ("violin", 54, .14, spread(VILLAGE_CHORDS_B, "3+4:3")),
		("harp", 78, .46, spread(VILLAGE_CHORDS, SKIPPING)), ("recorder", 78, .50, VILLAGE_A), ("cello", 78, .24, spread(VILLAGE_CHORDS, "1:3")),
		("harp", 102, .38, spread("F C", SKIPPING) + " | F2+C3+A3:3"),
	]},
	# An evening at the inn: warm, a little dance, nobody in a hurry.
	"inn": {"bpm": 126, "breath": 0.020, "tail": 4.0, "voices": [
		("harp", 0, .44, spread("G G", "1:1 3+4:1 3+4:1")),
		("harp", 6, .42, spread("G G D D D D D G G G D D D D D G", "1:1 3+4:1 3+4:1")), ("psaltery", 6, .42, INN_A), ("recorder", 30, .46, INN_A),
		("harp", 54, .42, spread("C G D G C G D G C G D G C G D G", "1:1 3+4:1 3+4:1")), ("recorder", 54, .46, INN_B), ("psaltery", 78, .42, INN_B),
		("cello", 54, .22, spread("C G D G C G D G C G D G C G D G", "1:3")),
		("harp", 102, .42, spread("G G D D D D D G", "1:1 3+4:1 3+4:1")), ("recorder", 102, .46, INN_A), ("psaltery", 102, .24, spread("G G D D D D D G", "r:1 4:2")), ("cello", 102, .22, spread("G G D D D D D G", "1:3")),
		("harp", 126, .40, "G2+D3+B3:3"),
	]},
	# The hermit's gorge: one line over a held tone, like singing alone in a small room.
	"ranft": {"bpm": 54, "breath": 0.040, "tail": 7.0, "voices": [
		("cello", 0, .24, "D2+A2:4 | " * 8 + "C2+G2:4 | D2+A2:4 | F2+C3:4 | D2+A2:4 | D2+A2:4 | D2+A2:4"),
		("recorder", 8, .36, "D4:2 F4:1 G4:1 | A4:4 | C5:1 B4:1 A4:1 G4:1 | A4:4 | r:2 A4:1 G4:1 | F4:2 G4:1 E4:1 | D4:4"),
		("harp", 36, .30, "C3:1 G3:1 E4:2 | D3:1 A3:1 F4:2 | F2:1 C3:1 A3:2 | D3:1 A3:1 E4:2"),
		("violin", 32, .18, "E4:4 | F4:2 D4:2 | A4:2 C5:2 | A4:4"),
		("recorder", 52, .30, "r:2 F4:1 E4:1 | D4:4"),
	]},
	# The meadow of the oath: the three notes alone, then answered.
	"ruetli": {"bpm": 56, "breath": 0.040, "tail": 7.0, "voices": [
		("cello", 0, .24, "D2+A2:4 | D2+A2:4 | G2+D3:4 | D2+A2:4 | B2+F#3:4 | G2+D3:4 | A2+E3:4 | D2+A2:4 | G2+D3:4 | D2+A2:4"),
		("piano", 2, .44, "A3:1 D4:1 | E4:4 | r:2 A3:1 D4:1 | F#4:3 E4:1 | D4:2 F#4:1 A4:1 | B4:3 A4:1 | A4:2 E4:2 | F#4:2 A3:1 D4:1 | E4:4 | D4:4"),
		("violin", 16, .20, "D4+F#4:4 | D4+G4:4 | C#4+E4:4 | D4+F#4:4"),
		("harp", 32, .30, "G3:1 D4:1 B4:2 | D3:1 A3:1 F#4:2"),
	]},
	# Goldau after the mountain fell: little, and it does not explain itself.
	"goldau_after": {"bpm": 52, "breath": 0.045, "tail": 7.0, "voices": [
		("cello", 0, .24, "A2+E3:4 | A2+E3:4 | F2+C3:4 | C3+G3:4 | D3+A3:4 | A2+E3:4 | D3:4 | E2+B2:4 | A2+E3:4 | A2+E3:4"),
		("piano", 4, .42, "E5:3 D5:1 | C5:2 A4:2 | G4:3 E4:1 | F4:2 A4:2 | E4:4 | r:1 F4:1 E4:1 D4:1 | B3:2 E4:2 | A3:4 | r:2 E4:2"),
		("violin", 16, .22, "F4:2 A4:2 | C5:4 | A4:4 | G4:4 | E4:4"),
	]},
	# The lake promenade in newer times: a small waltz from a hotel window.
	"promenade": {"bpm": 104, "breath": 0.018, "tail": 5.0, "voices": [
		("piano", 0, .30, spread("Cmaj7 G7 Cmaj7 A7 Dm7 G7 Fmaj7 Em7 Am7 G7 Cmaj7 A7 Dm7 G7 Fmaj7 Em7 G7 C", "1:1 3+4:1 3+4:1")),
		("piano", 6, .52, PROMENADE_A), ("piano", 30, .52, PROMENADE_B),
		("violin", 54, .30, PROMENADE_A), ("piano", 54, .32, spread("Cmaj7 A7 Dm7 G7 Fmaj7 Em7 Am7 G7 Cmaj7 A7 Dm7 G7 Fmaj7 Em7 G7 C", "1:1 3+4:1 3+4:1")),
		("piano", 78, .52, PROMENADE_B), ("violin", 78, .14, spread("Cmaj7 A7 Dm7 G7 Fmaj7 Em7 G7 C", "4:3")),
		("piano", 102, .34, "C3+G3+E4:3"),
	]},
	# Winter: high, thin and clear, like breath in the cold.
	"winter_1": {"bpm": 50, "breath": 0.050, "tail": 7.0, "voices": [
		("harp", 0, .30, "E3:1 B3:4 | C3:1 G3:4"), ("piano", 1, .36, "E5:1 B5:1 F#5:3 | r:1 D5:.5 E5:.5 B4:3"),
	]},
	"winter_2": {"bpm": 48, "breath": 0.050, "tail": 7.0, "voices": [
		("cello", 0, .18, "E2+B2:5 | r:1 A2+E3:5"), ("psaltery", 1, .30, "B4:1 E5:1 G5:3 | r:2 F#5:1 E5:4"),
	]},
	"winter_3": {"bpm": 52, "breath": 0.050, "tail": 7.0, "voices": [
		("piano", 0, .36, "G5:1 F#5:1 D5:3 | r:1 E5:1 B4:1 A4:4"), ("piano", 0, .24, "G2:1 D3:4 | r:1 E3:1 B3:4"),
	]},
	# First light: the line climbs.
	"dawn_1": {"bpm": 56, "breath": 0.045, "tail": 7.0, "voices": [
		("cello", 0, .20, "D2+A2:5 | G2+D3:4 | D2+A2:5"), ("piano", 1, .42, "D4:1 A4:1 D5:2 | r:1 B4:1 D5:1 F#5:1.5 | r:.5 E5:1 F#5:1 A5:3"),
	]},
	"dawn_2": {"bpm": 58, "breath": 0.040, "tail": 7.0, "voices": [
		("harp", 0, .36, "G2:.5 D3:.5 G3:.5 B3:.5 D4:2 | C3:.5 G3:.5 C4:.5 E4:.5 G4:2 | G2:.5 D3:.5 B3:.5 D4:.5 G4:3"), ("recorder", 2, .30, "D4:1 G4:1 B4:1.5 r:.5 | C5:1 B4:1 D5:4"), ("violin", 8, .12, "G4+B4:4"),
	]},
	# Last light: the line sinks and is content.
	"dusk_1": {"bpm": 52, "breath": 0.050, "tail": 7.0, "voices": [
		("piano", 0, .42, "F#5:1 E5:1 D5:1 A4:3 | r:.5 B4:.5 A4:1 F#4:3 | r:1 E4:1 F#4:1 D4:4"), ("piano", 0, .28, "D3:1 A3:5 | G2:1 D3:4 | A2:2 r:1 D3+A3:4"),
	]},
	"dusk_2": {"bpm": 50, "breath": 0.050, "tail": 7.0, "voices": [
		("violin", 1, .20, "B4:3 A4:1 | G4:4 | F#4:2 G4:2 | D4:4"), ("cello", 0, .22, "G2+D3:5 | C3+G3:4 | D3+A3:4 | G2+D3:4"), ("harp", 5, .30, "E4:2 G4:2 | D4:2 r:2 | G3:1 B3:1 D4:2"),
	]},
	# Rain on leaves: small steps, a little pensive, not sad.
	"rain_1": {"bpm": 62, "breath": 0.040, "tail": 6.0, "voices": [
		("piano", 0, .32, "A3:.5 E4:.5 C5:.5 E4:.5 A3:.5 E4:.5 B4:.5 E4:.5 | F3:.5 C4:.5 A4:.5 C4:.5 F3:.5 C4:.5 G4:.5 C4:.5 | D3:.5 A3:.5 F4:.5 A3:.5 E3:.5 B3:.5 G4:.5 B3:.5 | A3:.5 E4:.5 A4:3"),
		("recorder", 4, .24, "r:1 A4:1 C5:2 | D5:2 B4:2 | A4:3"),
	]},
	"rain_2": {"bpm": 58, "breath": 0.045, "tail": 6.0, "voices": [
		("harp", 0, .34, "D4:.5 F4:.5 A4:1 r:1 F4:.5 A4:.5 | C5:2 r:1 A4:.5 C5:.5 | G4:2 r:2 | D4:.5 F4:.5 E4:3"), ("cello", 0, .18, "D3:4 | F2+C3:4 | C3+G3:4 | D3+A3:4"),
	]},
}
