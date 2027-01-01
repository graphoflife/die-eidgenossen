class_name MoveVoices
extends AudioStreamPlayer
## Plays the short sounds of the player's own body from assets/audio/feet/, several at
## once: a new one never cuts off the end of the one before. No two sound alike.

const FOLDER: String = "feet/"
const VOICES: int = 8

## So much louder or softer (dB), higher or lower (share).
var uneven_db: float = 1.0
var uneven_pitch: float = 0.03


func _init() -> void:
	Sounds.make_buses()
	var many := AudioStreamPolyphonic.new()
	many.polyphony = VOICES
	stream = many
	bus = Sounds.STEPS


func say(id: String, loud: float, pitch: float = 1.0) -> void:
	var sound: AudioStream = Sounds.pick_ready(FOLDER + id)
	if sound == null:
		return
	if not playing:
		play()
	(get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(sound, 0.0,
			loud + randf_range(-uneven_db, uneven_db), pitch * randf_range(1.0 - uneven_pitch, 1.0 + uneven_pitch))


## Reads them from the disk before they are needed.
static func prepare(ids: Array[String]) -> void:
	var paths: Array[StringName] = []
	for id: String in ids:
		paths.append(StringName(FOLDER + id))
	Sounds.prepare(paths)
