class_name Acoustics
extends RefCounted
## How the place answers: echo of forest, street, room and open valley, and
## walls that swallow the outside.

var open_cutoff_hz: float = 20000.0
var indoor_cutoff_hz: float = 700.0
var indoor_drop_db: float = -10.0

var _filter: AudioEffectLowPassFilter
var _outside: int


func _init() -> void:
	Sounds.make_buses()
	_outside = AudioServer.get_bus_index(Sounds.OUTSIDE)
	_filter = AudioServer.get_bus_effect(_outside, 0)


func live(ear: Ear) -> void:
	_filter.cutoff_hz = open_cutoff_hz * pow(indoor_cutoff_hz / open_cutoff_hz, ear.inside)
	AudioServer.set_bus_volume_db(_outside, indoor_drop_db * ear.inside + Options.nature_db())
	var street: float = ear.walls * (1.0 - ear.inside)
	# Trunks throw back a short, soft echo; the open valley a long, thin one.
	_set_echo(Sounds.NEAR, 0.05 + 0.10 * ear.woods + 0.16 * street, lerpf(0.55, 0.42, street))
	_set_echo(Sounds.FAR, 0.26 + 0.10 * ear.woods + 0.06 * street, lerpf(0.88, 0.72, ear.woods))
	_set_echo(Sounds.INSIDE, 0.10 * ear.inside, 0.30)
	_set_echo(Sounds.STEPS, 0.015 + 0.10 * ear.inside + 0.09 * street + 0.03 * ear.cover, lerpf(0.25, 0.45, street))


func _set_echo(bus: StringName, wet: float, size: float) -> void:
	var echo: AudioEffectReverb = Sounds.echo_of(bus)
	echo.wet = wet
	echo.room_size = size
