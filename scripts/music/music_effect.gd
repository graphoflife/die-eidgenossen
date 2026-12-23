class_name MusicEffect
extends Node
## What the player's music does at this moment, for all who listen: how lively
## it is, how long it has gone on, and calls and tunes that everybody knows.

const GROUP: StringName = &"music_effect"

signal tune_known(tune: StringName, phrase: int)

## Notes of the last seconds, 1 = quick enough to dance.
var lively: float = 0.0
## Seconds of music without a longer pause, and seconds of silence.
var going_on: float = 0.0
var silence: float = 100.0
## Seconds the note has been held by now, and its pitch.
var held: float = 0.0
var hz: float = 0.0
var loud: float = 0.0
var instrument: StringName = &""

var _playing: Playing
var _ear: TuneEar


func _ready() -> void:
	add_to_group(GROUP)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var now: Playing = null if player == null else player.skill as Playing
	if now != _playing or not is_instance_valid(_playing):
		_playing = now
		instrument = &""
		if now != null and now.voice != null:
			instrument = now.instrument.id
			now.voice.began.connect(_on_note)
			_ear = TuneEar.new(now.voice)
			_ear.recognised.connect(tune_known.emit)
	lively = maxf(lively - delta * 0.16 * maxf(lively, 0.25), 0.0)
	var sounding: bool = now != null and now.voice != null and now.voice.note() >= 0
	silence = 0.0 if sounding else silence + delta
	held = held + delta if sounding else 0.0
	loud = now.voice.loudness() if sounding else 0.0
	if silence < 2.0:
		going_on += delta
	else:
		going_on = 0.0


func _on_note(note: int, _loud: float) -> void:
	held = 0.0
	hz = _playing.instrument.hz[note]
	lively = minf(lively + 0.13, 1.3)


## 0-1, how well one hears it from here.
func heard_at(at: Vector3) -> float:
	if silence > 0.5 or not is_instance_valid(_playing):
		return 0.0
	var far: float = at.distance_to(_playing.player.global_position)
	return clampf(_playing.instrument.reach * 4.0 * lerpf(0.4, 1.0, loud) / maxf(far, 1.0), 0.0, 1.0)


func player_place() -> Vector3:
	return _playing.player.global_position if is_instance_valid(_playing) else Vector3.INF
