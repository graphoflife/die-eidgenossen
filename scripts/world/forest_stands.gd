class_name ForestStands
extends RefCounted
## A wood is no even mixture: trees of one kind and one age stand together,
## firs on the shady side, and where old ones fell there are gaps. This says for
## every spot which stand it belongs to. It has dice of its own, so the trees
## keep their places when something here changes.

## Width of a stand and of a gap, metres (roughly).
const STAND: float = 130.0
const GAP: float = 34.0
## How clearly the stands part: 0 = every tree for itself, 1 = sharp borders.
const APART: float = 0.82
## Share of the dense wood that is a gap.
const GAPS: float = 0.09
## Height of young and of old stands compared with the average.
const AGES := Vector2(0.72, 1.26)
## Single old trees that stick out: share, how much taller.
const GIANTS := Vector2(0.035, 1.32)
## Brightness of dark and of light stands.
const TONES := Vector2(0.74, 1.20)
## Firs among the needle trees: on the sunny and on the shady side.
const FIRS := Vector2(0.35, 1.9)

var dice := RandomNumberGenerator.new()

var _noise: Image = NoiseTextures.soft_image()
## Share of the noise that is darker than each of 256 steps. The same for all, and long to count.
static var _counted := PackedFloat32Array()
static var _lock := Mutex.new()
var _ranks: PackedFloat32Array


func _init(number: int) -> void:
	dice.seed = number
	_lock.lock()
	if _noise.is_compressed():
		_noise.decompress()
	if _counted.is_empty():
		_counted = _count()
	_ranks = _counted
	_lock.unlock()


func _count() -> PackedFloat32Array:
	var ranks := PackedFloat32Array()
	ranks.resize(256)
	var side: int = NoiseTextures.SIZE
	for y: int in side:
		for x: int in side:
			ranks[int(_noise.get_pixel(x, y).r * 255.0)] += 1.0 / (side * side)
	for i: int in range(1, 256):
		ranks[i] += ranks[i - 1]
	return ranks


## Leaves or needles? share = how many of the trees here have leaves.
func is_leafy(at: Vector3, share: float) -> bool:
	return lerpf(dice.randf(), _rank(at, STAND, Vector2(17, 91)), APART) < share


func is_gap(at: Vector3) -> bool:
	return _rank(at, GAP, Vector2(133, 58)) < GAPS


func size(at: Vector3) -> float:
	var age: float = lerpf(AGES.x, AGES.y, _rank(at, STAND * 0.5, Vector2(71, 7)))
	return age * (GIANTS.y if dice.randf() < GIANTS.x else 1.0)


func tone(at: Vector3) -> float:
	return lerpf(TONES.x, TONES.y, _rank(at, STAND * 0.7, Vector2(201, 164)))


## How well firs do here compared with spruces. normal: of the ground; north is -z.
func firs(normal: Vector3) -> float:
	return lerpf(FIRS.x, FIRS.y, smoothstep(0.22, -0.22, normal.z))


## 0 to 1, every value equally often.
func _rank(at: Vector3, wide: float, from: Vector2) -> float:
	# One wave of the noise is about 62 pixels long, see noise_textures.gd.
	var p: Vector2 = Vector2(at.x, at.z) * 62.0 / wide + from
	var x: int = floori(p.x)
	var y: int = floori(p.y)
	var side: int = NoiseTextures.SIZE
	var above: float = lerpf(_noise.get_pixel(posmod(x, side), posmod(y, side)).r, _noise.get_pixel(posmod(x + 1, side), posmod(y, side)).r, p.x - x)
	var below: float = lerpf(_noise.get_pixel(posmod(x, side), posmod(y + 1, side)).r, _noise.get_pixel(posmod(x + 1, side), posmod(y + 1, side)).r, p.x - x)
	return _ranks[int(clampf(lerpf(above, below, p.y - y), 0.0, 1.0) * 255.0)]
