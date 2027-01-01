class_name LooseStones
extends MultiMeshInstance3D
## Pebbles lie on the ways. A foot that meets one sends it hopping on ahead,
## and it clicks. Nobody has to press anything.

@export var enabled: bool = true
@export var stones: int = 14
## New ones are laid where nobody sees them appear, metres.
@export var nearest: float = 13.0
@export var furthest: float = 26.0
@export var foot_reach: float = 0.24
@export var click_db: float = -8.0

var kicks: int = 0

var _at := PackedVector3Array()
var _way := PackedVector3Array()
var _spin := PackedFloat32Array()
var _size := PackedFloat32Array()
var _rolls := PackedByteArray()
var _next: int = 0
var _pause: float = 0.0
var _shape: TerrainShape = TerrainShape.shared()

@onready var _player: Player = get_parent()


## Whoever asks first for the material of the buildings reads its patterns from the disk. In the
## lab, where no house stands, that was here, and the picture stood for a second.
func build_ahead() -> void:
	material_override = BuildingParts.material()


func _ready() -> void:
	Ahead.finish(self)
	top_level = true
	global_transform = Transform3D.IDENTITY
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var sketch := MeshSketch.new()
	StoneWork.boulder(sketch, Transform3D.IDENTITY, Vector3(1.0, 0.72, 0.84), rng, Color(0.42, 0.40, 0.36, 1.0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = sketch.commit()
	multimesh.instance_count = stones
	custom_aabb = AABB(Vector3(-4000, -4000, -4000), Vector3(8000, 8000, 8000))
	visibility_range_end = 0.0
	_at.resize(stones)
	_way.resize(stones)
	_spin.resize(stones)
	_size.resize(stones)
	_rolls.resize(stones)
	for i: int in stones:
		_at[i] = Vector3(0, -1000, 0)
		_size[i] = rng.randf_range(0.045, 0.085)
		_put(i)


func land_changed(by: Vector3) -> void:
	_shape = Journey.stream.land_now()
	for i: int in stones:
		_at[i] += by
		_put(i)


func _process(delta: float) -> void:
	if not enabled:
		return
	_pause -= delta
	if _pause < 0.0:
		_pause = 0.12
		_lay_one()
	var here: Vector3 = _player.global_position
	var flat := Vector3(_player.velocity.x, 0, _player.velocity.z)
	for i: int in stones:
		if _rolls[i] == 1:
			_roll(i, delta)
		elif flat.length() > 1.2 and _player.is_on_floor() and absf(_at[i].y - here.y) < 0.3 \
				and Vector2(_at[i].x - here.x, _at[i].z - here.z).length() < foot_reach:
			_kick(i, flat)


## Looks at one stone at a time: too far away means it may lie elsewhere.
func _lay_one() -> void:
	_next = (_next + 1) % stones
	var here: Vector3 = _player.global_position
	if _rolls[_next] == 1 or _at[_next].distance_to(here) < furthest * 1.25 or Weather.snow_cover_at(here.y) > 0.2:
		return
	var angle: float = randf() * TAU
	var far: float = randf_range(nearest, furthest)
	var x: float = here.x + sin(angle) * far
	var z: float = here.z + cos(angle) * far
	if _shape.trodden_distance(x, z) > 0.45 or _shape.is_paved(x, z) or _shape.water_depth_at(x, z) > 0.0:
		return
	_at[_next] = Vector3(x, _shape.height_at(x, z) + _size[_next] * 0.2, z)
	_spin[_next] = randf() * TAU
	_put(_next)


func _kick(i: int, flat: Vector3) -> void:
	kicks += 1
	_rolls[i] = 1
	_way[i] = flat.rotated(Vector3.UP, randf_range(-0.45, 0.45)) * randf_range(1.05, 1.5) + Vector3.UP * randf_range(0.7, 1.5)
	SkillSounds.play(self, &"lift_stone", _at[i], click_db, randf_range(1.2, 1.7))


func _roll(i: int, delta: float) -> void:
	_way[i].y -= 9.8 * delta
	_at[i] += _way[i] * delta
	_spin[i] += _way[i].length() * delta / _size[i] * 0.8
	var floor_at: float = _shape.height_at(_at[i].x, _at[i].z) + _size[i] * 0.3
	if _at[i].y <= floor_at:
		_at[i].y = floor_at
		var up: Vector3 = _shape.normal_at(_at[i].x, _at[i].z)
		if _way[i].y < -0.7:
			SkillSounds.play(self, &"lift_stone", _at[i], click_db - 4.0 + minf(-_way[i].y, 2.0), randf_range(1.4, 2.1))
		_way[i] = _way[i].bounce(up) * 0.52 if _way[i].dot(up) < 0.0 else _way[i]
		_way[i] += Vector3(up.x, 0, up.z) * 6.0 * delta
		_way[i] *= exp(-1.9 * delta)
		if _way[i].length() < 0.25 or _shape.water_depth_at(_at[i].x, _at[i].z) > 0.05:
			_rolls[i] = 0
			if _shape.water_depth_at(_at[i].x, _at[i].z) > 0.05:
				SkillSounds.play(self, &"life_plop", _at[i], -6.0, 1.3)
				WaterRipples.touch(_at[i], 0.12, -0.02)
				_at[i].y = -1000.0
	_put(i)


func _put(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7) * Basis(Vector3.RIGHT, _spin[i]) * Basis.from_scale(Vector3.ONE * _size[i]), _at[i]))
