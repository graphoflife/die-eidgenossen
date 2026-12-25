class_name WaterLife
extends Node3D
## Shoals and plants of a basin, so that one sees how fast one swims. Fish part
## in front of a swimmer and close up again behind.

## [kind, how many, kilos, radius of the round, seconds for one round]
const SHOALS: Array[Array] = [[&"perch", 14, 0.9, 5.0, 17.0], [&"trout", 9, 2.6, 5.6, 14.0], [&"perch", 12, 0.5, 4.2, 12.0]]
const WEEDS: int = 200
const FEARS: float = 2.6

## The room for the fish, in this node; depth of the bed at a point.
var room: AABB
var bed: Callable

var _fish: Array[FishModel] = []
var _homes: Array[Vector4] = []
var _shoal_of: PackedInt32Array = []
var _off: PackedVector3Array = []
var _time: float = 0.0


func _init(space: AABB, bottom: Callable) -> void:
	room = space
	bed = bottom


## May run on another core.
func build(random_seed: int = 7) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = random_seed
	for s: int in SHOALS.size():
		var kind: FishKind = FishKind.all()[FishKind.all().find_custom(func(one: FishKind) -> bool: return one.id == SHOALS[s][0])]
		for i: int in int(SHOALS[s][1]):
			var one := FishModel.new(kind, float(SHOALS[s][2]) * dice.randf_range(0.7, 1.4))
			one.alive = 0.25
			one._time = dice.randf() * TAU
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(one)
			_fish.append(one)
			_shoal_of.append(s)
			_homes.append(Vector4(dice.randf_range(-0.9, 0.9), dice.randf_range(-0.55, 0.55), dice.randf_range(-0.9, 0.9), dice.randf_range(-0.16, 0.16)))
			_off.append(Vector3.ZERO)
	_plant(dice)


func _plant(dice: RandomNumberGenerator) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _leaf()
	many.instance_count = WEEDS
	for i: int in WEEDS:
		# In tufts along the sides, the middle stays free.
		@warning_ignore("integer_division")
		var tuft: int = i / 10
		dice.seed = 1000 + tuft
		var side: float = -1.0 if tuft % 2 == 0 else 1.0
		var x: float = room.get_center().x + side * room.size.x * dice.randf_range(0.27, 0.46)
		var z: float = room.end.z - room.size.z * dice.randf_range(0.03, 0.97)
		dice.seed = i * 31 + 5
		x += dice.randf_range(-0.45, 0.45)
		z += dice.randf_range(-0.45, 0.45)
		var foot: float = bed.call(-z)
		var high: float = minf(dice.randf_range(1.0, 2.7), (room.end.y - foot) * 0.8)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(1, maxf(high, 0.1), 1)), Vector3(x, foot, z)))
		many.set_instance_color(i, Color(dice.randf(), 0, 0))
	var made := MultiMeshInstance3D.new()
	made.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/basin_weed.gdshader")
	made.material_override = paint
	add_child(made)


## One leaf, one metre high.
static func _leaf() -> ArrayMesh:
	const STEPS: int = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in STEPS + 1:
		var t: float = float(i) / STEPS
		var wide: float = 0.055 * sin(PI * lerpf(0.25, 1.0, t))
		for side: float in [-1.0, 1.0]:
			tool.set_normal(Vector3(0, 0.4, 0.9))
			tool.set_uv(Vector2(side * 0.5 + 0.5, t))
			tool.add_vertex(Vector3(side * wide, t, 0))
	for i: int in STEPS:
		for corner: int in [0, 2, 1, 1, 2, 3]:
			tool.add_index(i * 2 + corner)
	return tool.commit()


func _process(delta: float) -> void:
	_time += delta
	var who := get_tree().get_first_node_in_group(&"player") as Node3D
	var person: Vector3 = to_local(who.global_position + Vector3.UP * 0.34) if who != null else Vector3.INF
	for i: int in _fish.size():
		var one: FishModel = _fish[i]
		var goal: Vector3 = _way_of(i, _time)
		var away: Vector3 = one.position - person
		var near: float = 1.0 - clampf(away.length() / FEARS, 0.0, 1.0)
		if near > 0.0:
			_off[i] += away.normalized() * near * 26.0 * delta
		_off[i] = (_off[i] * exp(-1.6 * delta)).limit_length(3.0)
		var next: Vector3 = _inside(goal + _off[i])
		var went: Vector3 = next - one.position
		one.position = one.position.lerp(next, 1.0 - exp(-7.0 * delta))
		one.alive = lerpf(one.alive, 0.22 + 0.6 * near, 1.0 - exp(-5.0 * delta))
		if went.length() > 0.004:
			var turned := Basis.looking_at((went * Vector3(1, 0.6, 1)).normalized() if absf(went.normalized().y) < 0.98 else Vector3.FORWARD)
			one.basis = one.basis.orthonormalized().slerp(turned, 1.0 - exp(-6.0 * delta))


## Each shoal goes its own oval round.
func _way_of(i: int, time: float) -> Vector3:
	var shoal: Array = SHOALS[_shoal_of[i]]
	var home: Vector4 = _homes[i]
	var share: float = (_shoal_of[i] + 0.5) / SHOALS.size()
	var a: float = TAU * time / float(shoal[4]) * (1.0 if _shoal_of[i] % 2 == 0 else -1.0) + home.w * 2.0
	var middle := Vector3(room.get_center().x, room.position.y + room.size.y * (0.32 + 0.20 * _shoal_of[i]), room.end.z - room.size.z * (0.10 + 0.72 * share))
	return middle + Vector3(cos(a) * room.size.x * 0.33, 0.25 * sin(a * 2.0), sin(a) * float(shoal[3])) + Vector3(home.x, home.y, home.z)


func _inside(at: Vector3) -> Vector3:
	var x: float = clampf(at.x, room.position.x + 0.4, room.end.x - 0.4)
	var z: float = clampf(at.z, room.position.z + 0.4, room.end.z - 0.4)
	return Vector3(x, clampf(at.y, float(bed.call(-z)) + 0.25, room.end.y - 0.3), z)
