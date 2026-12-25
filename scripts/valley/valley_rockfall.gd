class_name ValleyRockfall
extends Node3D
## What came down on the road: blocks as large as houses, their splinters, and trunks of
## the wood it tore along. The heap below them belongs to ValleyShape. Nobody gets over it:
## on its far side the stones roll away under the feet (ValleyEdges). The only way is the passage at the height of the road ("rock_passage" in land.json), which a
## story closes and opens with its own blocks.

## Half widths of the blocks in metres, from as high as a house down to rubble. The large ones
## come first, the smaller ones fill what is left between them.
@export var sizes: Array[Vector2] = [Vector2(5.0, 8.0), Vector2(2.6, 4.6), Vector2(1.3, 2.5), Vector2(0.65, 1.25), Vector2(0.28, 0.6)]
## So often a place is tried for each size.
@export var tries: Array[int] = [40, 900, 4500, 11000, 9000]
@export var face_tries: Array[int] = [0, 260, 900, 2200, 2600]
## Fewer corners the smaller they are, see RockShapes.
@export var details: Array[int] = [2, 2, 1, 0, 0]
## Fresh broken rock is lighter than the old walls.
@export var brightness := Vector2(1.25, 2.3)
@export var solid_from: float = 0.8
@export var small_reach: float = 140.0
## The heap on the map, metres.
@export var zone := Rect2(-350.0, -62.0, 118.0, 140.0)
## Share of the stones that have rolled out onto the meadow.
@export var rolled: float = 0.05
@export var trunk_count: int = 70
## Free of blocks before the passage: half its width, and metres towards the valley.
@export var free_ground := Vector2(8.0, 26.0)

const SEED: int = 5
const PER_STONE: int = 16
const CELL: float = 4.0
## The same for the large ones.
const WIDE_CELL: float = 12.0
const SOLID_CELL: float = 12.0
const PASSAGE_TOP: float = 7.0   ## metres above the square
const TRUNK_LONG: float = 10.0
const TRUNK_THICK: float = 0.22

var _shape: ValleyShape
var _middle: Vector2
var _face: Vector2
var _rng := RandomNumberGenerator.new()
## One body per square of the ground, so the physics takes them in one after the other.
var _solids: Dictionary[Vector2i, StaticBody3D] = {}
var _places: Dictionary[Vector2i, Array] = {}
## The largest blocks, for the trunks beneath them.
var _blocks: Array[Transform3D] = []
## Where stones lie: x, y, z, half width.
var _large: Dictionary[Vector2i, Array] = {}
var _near: Dictionary[Vector2i, Array] = {}
var _stones := PackedFloat32Array()
var _customs: Dictionary[Vector2i, Array] = {}


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_middle = ValleyPlan.point("rockfall")
	_face = ValleyPlan.point("rock_face")
	_rng.seed = SEED
	# Stacking takes seconds, so the finished heap is kept like the land itself.
	var store: LandStore = LandStore.open(["rockfall", TerrainShape.place])
	var stones: PackedFloat32Array = store.recall(&"stones", _stack)
	store.close()
	# The same colours and trunks, whether it was stacked just now or not.
	_rng.seed = SEED + 1
	for i: int in range(0, stones.size(), PER_STONE):
		var turn := Basis(Vector3(stones[i + 3], stones[i + 4], stones[i + 5]), Vector3(stones[i + 6], stones[i + 7], stones[i + 8]), Vector3(stones[i + 9], stones[i + 10], stones[i + 11]))
		_put(int(stones[i + 12]) as RockShapes.Kind, int(stones[i + 13]), int(stones[i + 14]), Transform3D(turn, Vector3(stones[i], stones[i + 1], stones[i + 2])), stones[i + 15])
	_show()
	_lay_trunks()


## Every stone: place, three axes, kind, number, group, half width.
func _stack() -> PackedFloat32Array:
	_stones.clear()
	_pile(0)
	_wall_up(_face.x, 1.0)
	_wall_up(ValleyPlan.point("rock_through").x, -1.0)
	for group: int in range(1, sizes.size()):
		_pile(group)
	return _stones


## Stones of one size: on the ground or between those that lie already, never inside another.
func _pile(group: int) -> void:
	for i: int in tries[group]:
		var at := Vector2(_rng.randf_range(zone.position.x, zone.end.x), _rng.randf_range(zone.position.y, zone.end.y))
		var size: float = lerpf(sizes[group].x, sizes[group].y, pow(_rng.randf(), 1.5))
		if not _shape.is_rubble(at) and (_rng.randf() > rolled or group < 2 or at.x < _face.x or _shape.trodden_distance(at.x, at.y) < size + 1.5):
			continue
		var ground: float = _shape.ground_before(at)
		var up := Vector3(_shape.ground_before(at - Vector2(1, 0)) - _shape.ground_before(at + Vector2(1, 0)), 2.0, _shape.ground_before(at - Vector2(0, 1)) - _shape.ground_before(at + Vector2(0, 1))).normalized()
		# On a slope anywhere between foot and head, half of it in the rubble.
		var place := Vector3(at.x, ground, at.y) + up * size * _rng.randf_range(0.0, 0.3)
		_lay(group, size, place)


## The upright faces before and behind the passage, from the ground up: each stone rests on others.
func _wall_up(x: float, out: float) -> void:
	for group: int in range(1, sizes.size()):
		for i: int in face_tries[group]:
			var size: float = lerpf(sizes[group].x, minf(sizes[group].y, 3.4), _rng.randf())
			var place := Vector3(x + out * 2.0, ValleyShape.LEVEL + 2.6 + 19.0 * float(i) / face_tries[group], _face.y + _rng.randf_range(-13.0, 13.0))
			for step: int in 40:
				if _shape.ground_before(Vector2(place.x, place.z)) > place.y:
					break
				place.x -= out * 0.25
			place.x -= out * size * _rng.randf_range(0.0, 0.35)
			_lay(group, size, place)


func _lay(group: int, size: float, place: Vector3) -> void:
	if _is_in_the_way(place, size) or not _has_room(place, size):
		return
	var stone := Vector4(place.x, place.y, place.z, size)
	var grid: Dictionary[Vector2i, Array] = _near if group > 1 else _large
	(grid.get_or_add(Vector2i((Vector2(place.x, place.z) / (CELL if group > 1 else WIDE_CELL)).floor()), [] as Array[Vector4]) as Array[Vector4]).append(stone)
	var kind := RockShapes.Kind.BLOCK if _rng.randf() < 0.8 else RockShapes.Kind.SPLINTER
	var stretch := Vector3(_rng.randf_range(0.8, 1.2), _rng.randf_range(0.8, 1.2), _rng.randf_range(0.8, 1.2))
	# However it came to rest.
	var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf() * TAU, _rng.randf_range(-0.9, 0.9)))
	turn *= Basis.from_scale(stretch * size)
	_stones.append_array([place.x, place.y, place.z, turn.x.x, turn.x.y, turn.x.z, turn.y.x, turn.y.y, turn.y.z, turn.z.x, turn.z.y, turn.z.z,
			kind, 0 if group > 2 else _rng.randi() % RockShapes.PER_KIND, group, size])


## The passage and the ground before and behind it stay free.
func _is_in_the_way(place: Vector3, size: float) -> bool:
	var high: float = place.y - size * 1.1 - ValleyShape.LEVEL
	var beside: float = absf(place.z - _face.y) - size * 1.15
	var through: float = ValleyPlan.point("rock_through").x
	if place.x + size > through - 14.0 and place.x - size < _face.x + free_ground.y and beside < 1.7 and high < PASSAGE_TOP:
		return true
	return place.x + size * 1.1 > _face.x + 1.7 and place.x < _face.x + free_ground.y and beside < free_ground.x - 1.5


func _has_room(place: Vector3, size: float) -> bool:
	return _is_free_of(_large, WIDE_CELL, place, size) and _is_free_of(_near, CELL, place, size)


func _is_free_of(grid: Dictionary[Vector2i, Array], wide: float, place: Vector3, size: float) -> bool:
	var cell := Vector2i((Vector2(place.x, place.z) / wide).floor())
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var stones: Variant = grid.get(cell + Vector2i(dx, dz))
			if stones != null:
				for other: Vector4 in stones:
					if _touches(place, size, other):
						return false
	return true


func _touches(place: Vector3, size: float, other: Vector4) -> bool:
	var nearest: float = maxf(size, other.w) * 0.82 + minf(size, other.w) * 0.35
	return place.distance_squared_to(Vector3(other.x, other.y, other.z)) < nearest * nearest


func _put(kind: RockShapes.Kind, number: int, group: int, place: Transform3D, size: float) -> void:
	var key := Vector2i(kind * RockShapes.PER_KIND + number, group)
	(_places.get_or_add(key, [] as Array[Transform3D]) as Array[Transform3D]).append(place)
	(_customs.get_or_add(key, [] as Array[Color]) as Array[Color]).append(Color(_rng.randf_range(brightness.x, brightness.y), 0.0, _rng.randf(), 0.0))
	if size > sizes[1].x:
		_blocks.append(place)
	if size < solid_from:
		return
	var form := ConvexPolygonShape3D.new()
	form.points = Transform3D(place.basis, Vector3.ZERO) * RockShapes.hull(kind, number)
	_solid(form, Transform3D(Basis.IDENTITY, place.origin))


func _solid(form: Shape3D, place: Transform3D) -> void:
	var key := Vector2i((Vector2(place.origin.x, place.origin.z) / SOLID_CELL).floor())
	if not _solids.has(key):
		var made := StaticBody3D.new()
		made.position = Vector3((key.x + 0.5) * SOLID_CELL, 0.0, (key.y + 0.5) * SOLID_CELL)
		add_child(made)
		_solids[key] = made
	var body: StaticBody3D = _solids[key]
	var holder: int = body.create_shape_owner(body)
	body.shape_owner_set_transform(holder, place.translated(-body.position))
	body.shape_owner_add_shape(holder, form)


func _show() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/boulder.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	material.set_shader_parameter(&"height_tex", _shape.height_texture)
	material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	material.set_shader_parameter(&"tumbled", 1.0)
	var origin: Vector3 = _shape.on_ground(_middle)
	for key: Vector2i in _places:
		@warning_ignore("integer_division")
		var form: ArrayMesh = RockShapes.mesh((key.x / RockShapes.PER_KIND) as RockShapes.Kind, key.x % RockShapes.PER_KIND, details[key.y])
		var drawn: MultiMeshInstance3D = Planting.make(form, _places[key], _customs[key], origin, material)
		if key.y > 2:
			drawn.visibility_range_end = small_reach
		else:
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(drawn)


## Trunks stand askew out of the stones, crowns torn off.
func _lay_trunks() -> void:
	var wood: Array[ArrayMesh] = [DeadWoodMeshes.fresh_trunk(), DeadWoodMeshes.uprooted()]
	var places: Array[Array] = [[] as Array[Transform3D], [] as Array[Transform3D]]
	var customs: Array[Array] = [[] as Array[Color], [] as Array[Color]]
	for i: int in trunk_count:
		var at: Vector2 = _middle + Vector2(_rng.randf_range(-4.0, 34.0), _rng.randf_range(-44.0, 20.0))
		# Most lie half under a block that came after them.
		if i % 3 > 0 and not _blocks.is_empty():
			var block: Transform3D = _blocks[_rng.randi() % _blocks.size()]
			at = Vector2(block.origin.x + _rng.randf_range(1.0, 3.0), block.origin.z + _rng.randf_range(-2.0, 2.0))
		var size: float = _rng.randf_range(1.1, 1.9)
		# Across the view from the valley: pointing at the eye they would look like posts.
		var flat := Vector2.from_angle((1.0 if i % 4 < 2 else -1.0) * _rng.randf_range(0.8, 1.6))
		var along: Vector3 = Vector3(flat.x, _rng.randf_range(-0.12, 0.30), flat.y).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized()
		var turn := Basis(along, side.cross(along), side)
		var foot := Vector3(at.x, _shape.ground_before(at) + 0.8, at.y)
		var is_in_the_way: bool = false
		for part: float in [0.0, 0.35, 0.7, 1.0]:
			var spot: Vector2 = at + flat * TRUNK_LONG * size * part
			is_in_the_way = is_in_the_way or absf(spot.y - _face.y) < free_ground.x + 1.0 and spot.x > _face.x - 14.0 and spot.x < _face.x + free_ground.y
			is_in_the_way = is_in_the_way or spot.x > _face.x and _shape.trodden_distance(spot.x, spot.y) < 3.5
		if is_in_the_way:
			continue
		# Lies on the stones with both ends, the thin one a little higher.
		var tip: Vector2 = at + flat * TRUNK_LONG * size
		var rise: float = _shape.ground_before(tip) + _rng.randf_range(1.0, 3.2) - foot.y
		if absf(rise) > TRUNK_LONG * size * 0.7:
			continue
		along = Vector3(flat.x * TRUNK_LONG * size, rise, flat.y * TRUNK_LONG * size).normalized()
		side = along.cross(Vector3.UP).normalized()
		turn = Basis(along, side.cross(along), side)
		if _shape.trodden_distance(at.x + flat.x * TRUNK_LONG, at.y + flat.y * TRUNK_LONG) < 3.0:
			continue
		var which: int = i % 2
		(places[which] as Array[Transform3D]).append(Transform3D(turn.scaled_local(Vector3.ONE * size), foot))
		(customs[which] as Array[Color]).append(Color(_rng.randf_range(0.9, 1.2), 1.0, _rng.randf(), 13))
		var form := CapsuleShape3D.new()
		form.radius = TRUNK_THICK * size
		form.height = TRUNK_LONG * size
		_solid(form, Transform3D(Basis(along.cross(side), along, side), foot + along * form.height * 0.5))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/foliage.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	material.set_shader_parameter(&"leaf_tex", Patterns.stack())
	material.set_shader_parameter(&"tree_height", 5.0)
	for which: int in 2:
		if not places[which].is_empty():
			var drawn: MultiMeshInstance3D = Planting.make(wood[which], places[which], customs[which], _shape.on_ground(_middle), material)
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(drawn)
