class_name RockWall
extends Node3D
## Boulders that block a way, several layers deep. One strikes the front layer;
## it cracks, one boulder bursts, then the whole layer comes down and one goes a
## step further in. Nothing breaks by itself. Knows no story: share(),
## stages_done and the signals tell how far it is.

signal blow_fell(share: float)
## number: 1 = the first layer is down.
signal stage_broken(number: int)
signal opened

## What one usual blow with the pickaxe is worth, see WieldWeapon and Hit.
const USUAL_BLOW: float = 1.5

## The way that is blocked, metres. It leads to -z, one strikes from +z.
@export var wide: float = 3.0
@export var high: float = 3.0
@export var deep: float = 5.0
@export var stages: int = 3
## Usual blows with the pickaxe for one layer; a strong one counts for two.
@export var blows: float = 4.0
## The boulders stand at most so far apart, and are so large against that.
@export var apart: float = 1.45
@export var swells: Vector2 = Vector2(0.72, 0.84)
@export var pieces_each: int = 4
@export var seed_number: int = 5
## Layers that are down already, as a saved game says; set before it enters the scene.
@export var stages_done: int = 0
## Blocks of every size, lying as they fell and leaning on the slope, instead of boulders in rows.
@export var fallen: bool = false
## Of fallen blocks: brightness as in the heap around, and how far the foot of the front reaches out, metres.
@export var brightness := Vector2(1.25, 2.3)
@export var leans: float = 1.1
## Blows only ring on it, nothing cracks.
@export var locked: bool = false

var _left: float = 0.0
var _early: bool = false
var _layers: Array[Array] = []
## Keeps a layer closed when the first boulder is out of it.
var _slabs: Array[StaticBody3D] = []
var _last_blow: int = -1


## foot: middle of the way in, on the ground. inwards: where the way leads.
static func make(foot: Vector3, inwards: Vector3, how_wide: float, how_high: float, how_deep: float, blows_per_stage: float = 4.0, done: int = 0) -> RockWall:
	var it := RockWall.new()
	it.wide = how_wide
	it.high = how_high
	it.deep = how_deep
	it.blows = blows_per_stage
	it.stages_done = done
	it.transform = Transform3D(Basis.looking_at(Vector3(inwards.x, 0, inwards.z).normalized(), Vector3.UP), foot)
	return it


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	_left = blows
	for i: int in stages:
		var stands: bool = i >= stages_done
		_layers.append((_fallen_layer(i, rng) if fallen else _layer(i, rng)) if stands else [])
		_slabs.append(_slab(i) if stands else null)


## 0 = untouched, 1 = open.
func share() -> float:
	return 1.0 if is_open() else (stages_done + 1.0 - _left / blows) / stages


func is_open() -> bool:
	return stages_done >= stages


## Foot of the layer one strikes now, in the world.
func front() -> Vector3:
	return to_global(Vector3(0, 0, -stages_done * deep / stages))


func _middle_of(number: int) -> float:
	return -number * deep / stages - apart * 0.5


func _layer(number: int, rng: RandomNumberGenerator) -> Array[WallRock]:
	var all: Array[WallRock] = []
	var columns: int = maxi(ceili(wide / apart), 1)
	var rows: int = maxi(ceili(high / apart), 1)
	var size: float = maxf(wide / columns, high / rows)
	for row: int in rows:
		for column: int in columns:
			var at := Vector3((column + 0.5) / columns * wide - wide * 0.5, (row + 0.45) / rows * high, _middle_of(number))
			at += Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.06, 0.06), rng.randf_range(-0.18, 0.18))
			# With this luck no crystal is inside.
			var it := WallRock.new(LyingRocks.single(to_global(at), size * rng.randf_range(swells.x, swells.y), rng.randi() % RockShapes.PER_KIND, rng.randf_range(0.02, 0.07), rng.randf() * TAU))
			it.wall = self
			it.most_pieces = pieces_each
			add_child(it)
			all.append(it)
	return all


## Large blocks close the way, small ones fill what is left between them.
func _fallen_layer(number: int, rng: RandomNumberGenerator) -> Array[WallRock]:
	var all: Array[WallRock] = []
	var large: float = apart * 1.25
	var rows: int = maxi(ceili(high / large), 1)
	for row: int in rows:
		var up: float = (row + 0.45) / rows
		# Each row is set off against the one below, and towards the top there are fewer.
		var columns: int = maxi(ceili(wide / large) - (1 if row == rows - 1 and rows > 1 else 0), 1)
		for column: int in columns:
			var along: float = (column + 0.5 + (0.22 if row % 2 == 0 else -0.22)) / columns
			var at := Vector3((along - 0.5) * wide + rng.randf_range(-0.25, 0.25), up * high + rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
			all.append(_tumble(at, large * rng.randf_range(0.60, 0.84), number, rng))
	for i: int in ceili(wide * high * 0.45):
		var at := Vector3(rng.randf_range(-0.55, 0.55) * wide, pow(rng.randf(), 1.6) * high * 0.95, rng.randf_range(0.25, 0.75))
		all.append(_tumble(at, rng.randf_range(0.20, 0.52), number, rng))
	return all


func _tumble(at: Vector3, half: float, number: int, rng: RandomNumberGenerator) -> WallRock:
	at.z += _middle_of(number) + (leans * (1.0 - at.y / high) if number == 0 else 0.0)
	var turn := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.9, 0.9)))
	turn *= Basis.from_scale(Vector3(rng.randf_range(0.8, 1.2), rng.randf_range(0.8, 1.2), rng.randf_range(0.8, 1.2)) * half)
	# With this luck no crystal is inside.
	var it: WallRock = WallRock.tumbled(to_global(at), half, turn, rng.randi() % RockShapes.PER_KIND, rng.randf_range(0.02, 0.07), rng.randf_range(brightness.x, brightness.y))
	it.wall = self
	it.most_pieces = pieces_each if half > 0.55 else 1
	add_child(it)
	return it


func _slab(number: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	BuildingParts.add_box(body, Vector3(0, high * 0.5, _middle_of(number)), Vector3(wide, high, 0.5))
	return body


## The slab was hit between the boulders.
func take_hit(hit: Hit) -> StringName:
	if is_open():
		return &"stone"
	var best: WallRock = _layers[stages_done][0]
	for one: WallRock in _layers[stages_done]:
		if one.global_position.distance_squared_to(hit.at) < best.global_position.distance_squared_to(hit.at):
			best = one
	return blow_on(best, hit)


func blow_on(rock: WallRock, hit: Hit) -> StringName:
	var worth: float = hit.bite(&"stone") / USUAL_BLOW
	if locked or is_open() or worth <= 0.0 or hit.missile != null:
		return &"stone"
	# One swing may touch several boulders, and is one blow all the same.
	if Engine.get_physics_frames() == _last_blow:
		return Hit.SILENT
	_last_blow = Engine.get_physics_frames()
	_left -= worth
	var done: float = clampf(1.0 - _left / blows, 0.0, 1.0)
	rock.show_blow(hit, worth, done)
	var layer: Array = _layers[stages_done]
	if _left <= 0.05:
		_bring_down(hit.way)
	else:
		for one: WallRock in layer:
			if one != rock:
				one.shake(hit.way, done * 0.8)
		if done >= 0.5 and not _early and rock in layer:
			_early = true
			layer.erase(rock)
			rock.fall_apart(hit.way)
	blow_fell.emit(share())
	return Hit.SILENT


func _bring_down(from: Vector3) -> void:
	for one: WallRock in _layers[stages_done]:
		one.fall_apart(from)
	_layers[stages_done].clear()
	_slabs[stages_done].queue_free()
	stages_done += 1
	_left = blows
	_early = false
	stage_broken.emit(stages_done)
	if is_open():
		opened.emit()
