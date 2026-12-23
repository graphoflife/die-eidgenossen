class_name WindSounds
extends Node3D
## Wind in grass, needles, leaves and around houses. The gusts are the same
## patches of noise that bend the grass (shaders/include/wind.gdshaderinc), so
## one hears the gust that one sees.

const SIDES: int = 4
## Wind speed, m/s, at which everything roars.
const STORM: float = 15.0
## Ridges and hollows: compared with the ground so far away, metres ...
const LOOK_AROUND: float = 70.0
## ... and so much higher or lower counts fully.
const FULL_HEIGHT: float = 22.0
## Share of the wind one hears in a hollow and on a ridge.
const HOLLOW: float = 0.65
const RIDGE: float = 1.3

var volume: float = 1.0

var _grass: LoopRing
var _needles: LoopRing
var _leaves: LoopRing
var _low: AudioStreamPlayer
var _gap: AudioStreamPlayer
var _noise: Image
var _open: float = 1.0
var _open_wish: float = 1.0
var _look: float = 0.0


func _ready() -> void:
	_grass = LoopRing.make(self, &"wind_grass", SIDES, 0.0)
	_needles = LoopRing.make(self, &"wind_needles", SIDES, 0.5)
	_leaves = LoopRing.make(self, &"wind_leaves", SIDES, 1.1)
	_low = Sounds.player(self, &"wind_low", Sounds.OUTSIDE, true)
	_gap = Sounds.player(self, &"wind_gap", Sounds.OUTSIDE, true)
	for player: AudioStreamPlayer in [_low, _gap]:
		player.volume_linear = 0.0
		player.play(randf_range(0.0, 15.0))
	_noise = NoiseTextures.soft().get_image()


func live(delta: float, ear: Ear) -> void:
	_feel_height(delta, ear)
	var blow: float = clampf(Weather.wind.length() / STORM * _open, 0.0, 1.2)
	var leafy: float = Season.pick(0.55, 1.0, 0.85, 0.0)
	var white: float = 1.0 - 0.7 * Weather.snow_cover_at(ear.at.y)
	for ring: LoopRing in [_grass, _needles, _leaves]:
		ring.look(delta, ear.at, _woods.bind(ear))
	for i: int in SIDES:
		_grass.wish(i, volume * 0.62 * _strength(_grass.spot(i, ear.at), blow) * white * (1.0 - _grass.share(i) * 0.6) * (1.0 - 0.8 * ear.walls))
		_needles.wish(i, volume * 0.60 * _strength(_needles.spot(i, ear.at), blow) * lerpf(0.12, 1.0, _needles.share(i)))
		_leaves.wish(i, volume * 0.60 * _strength(_leaves.spot(i, ear.at), blow) * leafy * lerpf(0.10, 0.8, _leaves.share(i)))
	for ring: LoopRing in [_grass, _needles, _leaves]:
		ring.live(delta, ear.at)
	var here: float = gust(ear.at)
	var blend: float = 1.0 - exp(-1.5 * delta)
	_low.volume_linear = lerpf(_low.volume_linear, volume * 0.9 * pow(blow, 1.7) * (0.5 + 0.7 * here), blend)
	_low.pitch_scale = lerpf(0.85, 1.15, clampf(blow * (0.6 + 0.4 * here), 0.0, 1.0))
	# Eaves, gables and doors only sing when it really blows.
	var corners: float = maxf(maxf(ear.walls, ear.inside), 0.25 * smoothstep(0.6, 1.0, blow))
	_gap.volume_linear = lerpf(_gap.volume_linear, volume * 0.85 * smoothstep(0.35, 1.0, blow) * corners * (0.4 + 0.8 * here), blend)


## A ridge lies in the wind, a hollow is quiet.
func _feel_height(delta: float, ear: Ear) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.6
		var here := Vector2(ear.at.x, ear.at.z)
		var around: float = 0.0
		for i: int in SIDES:
			around += ear.shape.on_ground(here + Vector2.from_angle(TAU * i / SIDES) * LOOK_AROUND, 0.0).y / SIDES
		var above: float = clampf((ear.shape.on_ground(here, 0.0).y - around) / FULL_HEIGHT, -1.0, 1.0)
		_open_wish = lerpf(1.0, RIDGE, above) if above > 0.0 else lerpf(1.0, HOLLOW, -above)
	_open = lerpf(_open, _open_wish, 1.0 - exp(-0.7 * delta))


## 0-1, the same gust as in the shaders.
func gust(at: Vector3) -> float:
	var p: Vector2 = (Vector2(at.x, at.z) - Weather.wind_travel * 1.5) * 0.0065
	var x: int = int(fposmod(p.x, 1.0) * _noise.get_width())
	var y: int = int(fposmod(p.y, 1.0) * _noise.get_height())
	return smoothstep(0.28, 0.72, _noise.get_pixel(mini(x, _noise.get_width() - 1), mini(y, _noise.get_height() - 1)).r)


func _strength(at: Vector3, blow: float) -> float:
	return 1.15 * blow * (0.18 + 1.0 * gust(at))


func _woods(at: Vector3, ear: Ear) -> float:
	return ear.shape.forest_at(at.x, at.z, at.y)
