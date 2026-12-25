extends Node3D
## Everything the valley sounds like. Creates the parts, tells them each frame
## where the ear is, and holds the volumes. Weather, time, season and rooms are
## only read. Voices of animals: life_sounds.gd; steps: footsteps.gd.

@export_group("Loudness")
## The one volume for everything.
@export_range(0.0, 1.0) var master_volume: float = 0.9
@export_range(0.0, 2.0) var wind_volume: float = 1.0
@export_range(0.0, 2.0) var rain_volume: float = 1.0
@export_range(0.0, 2.0) var water_volume: float = 1.0
@export_range(0.0, 2.0) var bell_volume: float = 1.0
@export_range(0.0, 2.0) var thunder_volume: float = 1.0
## Axe, cowbells, voices in the town.
@export_range(0.0, 2.0) var place_volume: float = 1.4
@export_range(0.0, 2.0) var step_volume: float = 1.0
@export_group("Muffled indoors")
@export var indoor_cutoff_hz: float = 700.0
@export var indoor_drop_db: float = -10.0
@export_group("Times")
## The bell rings for the three daily prayers.
@export var prayer_hours: Array[int] = [6, 12, 19]

var inside: float = 0.0

var _ear := Ear.new()
var _acoustics := Acoustics.new()
var _wind := WindSounds.new()
var _rain_sounds := RainSounds.new()
var _water := WaterSounds.new()
var _bells := BellsAndThunder.new()
var _places := PlaceSounds.new()
var _creak: AudioStreamPlayer
var _next_creak: float = 9.0
## Read by tools/walk_test.gd.
var _rain: AudioStreamPlayer
var _river: AudioStreamPlayer3D


func _ready() -> void:
	Options.usual_volume = master_volume
	Options.apply_volume()
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(Sounds.STEPS), step_volume)
	_acoustics.indoor_cutoff_hz = indoor_cutoff_hz
	_acoustics.indoor_drop_db = indoor_drop_db
	_wind.volume = wind_volume
	_rain_sounds.volume = rain_volume
	_water.volume = water_volume
	_bells.bell_volume = bell_volume
	_bells.thunder_volume = thunder_volume
	_bells.prayer_hours = prayer_hours
	_places.volume = place_volume
	for part: Node in [_wind, _rain_sounds, _water, _bells, _places]:
		add_child(part)
	_rain = _rain_sounds.wash
	_river = _water.river
	_creak = Sounds.player(self, &"creak_1", Sounds.INSIDE)
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		room.inside_changed.connect(func(amount: float) -> void: inside = amount)


func _process(delta: float) -> void:
	_ear.inside = inside
	if not _ear.listen(self, delta):
		return
	_acoustics.live(_ear)
	_wind.live(delta, _ear)
	_rain_sounds.live(delta, _ear)
	_water.live(delta, _ear)
	_places.live(delta, _ear)
	_creak_in_wind(delta)


## Beams work when the wind leans on the house.
func _creak_in_wind(delta: float) -> void:
	var blow: float = clampf(Weather.wind.length() / 18.0, 0.0, 1.0)
	_next_creak -= delta * (0.4 + blow * 2.0)
	if _next_creak <= 0.0 and inside > 0.5:
		_next_creak = randf_range(8.0, 26.0)
		_creak.stream = Sounds.pick(&"creak")
		_creak.volume_linear = randf_range(0.12, 0.35)
		_creak.pitch_scale = randf_range(0.6, 0.95)
		_creak.play()
