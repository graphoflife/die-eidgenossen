class_name RainSounds
extends Node3D
## Rain: a soft wash from far away and single drops on what really lies around
## the listener - grass, leaves, stone, water. Under a roof one hears the roof.
## When the rain is over, trees and eaves drip on.

const SIDES: int = 3
const GROUNDS: Array[StringName] = [&"rain_grass", &"rain_leaves", &"rain_stone", &"rain_water"]

var volume: float = 1.0

## The far wash; also read by tools/walk_test.gd.
var wash: AudioStreamPlayer

var _rings: Dictionary = {}
var _light: LoopRing
var _roof: AudioStreamPlayer
var _drips: SoundPool
var _next_drip: float = 1.0


func _ready() -> void:
	wash = Sounds.player(self, &"rain_far", Sounds.OUTSIDE, true)
	_roof = Sounds.player(self, &"rain_roof", Sounds.INSIDE, true)
	for player: AudioStreamPlayer in [wash, _roof]:
		player.volume_linear = 0.0
		player.play(randf_range(0.0, 20.0))
	for i: int in GROUNDS.size():
		_rings[GROUNDS[i]] = LoopRing.make(self, GROUNDS[i], SIDES, i * 0.6)
	_light = LoopRing.make(self, &"rain_light", SIDES, 0.3)
	_drips = SoundPool.make(self, 5, 25.0)


func live(delta: float, ear: Ear) -> void:
	var rain: float = Weather.rainfall_at(ear.at.y)
	var heavy: float = smoothstep(0.15, 0.9, rain)
	var open: float = 1.0 - 0.65 * ear.cover
	wash.volume_linear = volume * pow(rain, 0.8) * 0.68 * (1.0 - 0.3 * ear.inside)
	_roof.volume_linear = volume * 0.75 * pow(rain, 0.7) * maxf(ear.inside, 0.45 * ear.cover)
	for id: StringName in GROUNDS:
		var ring: LoopRing = _rings[id]
		if heavy > 0.0:
			ring.look(delta, ear.at, _share.bind(id, ear))
		for i: int in SIDES:
			ring.wish(i, volume * 0.38 * heavy * open * ring.share(i))
		ring.live(delta, ear.at)
	for i: int in SIDES:
		_light.wish(i, volume * 0.8 * smoothstep(0.02, 0.2, rain) * (1.0 - 0.35 * heavy) * open)
	_light.live(delta, ear.at)
	_drip(delta, ear, rain)


## How much of the ground at this place is of this kind.
func _share(at: Vector3, id: StringName, ear: Ear) -> float:
	var water: bool = ear.shape.is_wet(at.x, at.z)
	var paved: bool = ear.shape.is_paved(at.x, at.z)
	var trees: float = ear.shape.forest_at(at.x, at.z, at.y)
	match id:
		&"rain_water":
			return 1.0 if water else 0.0
		&"rain_stone":
			return 0.8 if paved and not water else 0.0
		&"rain_leaves":
			return trees * float(Season.pick(0.8, 1.0, 0.9, 0.35))
	return 0.0 if water or paved else 1.0 - 0.7 * trees


func _drip(delta: float, ear: Ear, rain: float) -> void:
	_next_drip -= delta
	if _next_drip > 0.0:
		return
	var eaves: float = maxf(ear.walls, ear.cover)
	var source: float = maxf(ear.woods, eaves) * smoothstep(0.05, 0.6, Weather.wetness) * (1.0 - 0.6 * rain)
	_next_drip = randf_range(0.10, 0.9) / maxf(source, 0.08)
	if source > 0.08 and Weather.temperature_at(ear.at.y) > 0.0 and ear.inside < 0.5:
		var angle: float = randf() * TAU
		var place: Vector3 = ear.at + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(2.0, 9.0)
		place.y = maxf(ear.shape.height_at(place.x, place.z), ear.at.y - 3.0)
		_drips.say(&"drip", place, -15.0 + linear_to_db(volume), 3.0, 0.2)
