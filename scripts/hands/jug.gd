class_name Jug
extends Carried
## A clay jug. It bears one hard knock, and no fall.

const CLAY := Color(0.42, 0.17, 0.08, 0.0)
## Falling faster than this it breaks, metres per second.
@export var breaks_at: float = 1.6

var knocks: int = 0


func _init() -> void:
	title = "jug"
	weight = 1.0


func _ready() -> void:
	super()
	add_child(_draw())


func grip_thick() -> float:
	return 0.0115


func grip() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0.155, 0.125))


func place_in_hand(side: float, raised: float) -> Transform3D:
	# Full of water: it hangs from a long arm beside the thigh, the handle outside in the fist.
	# Lifted to be put down, the handle comes back towards the body.
	var turn := Basis(Vector3.UP, side * lerpf(1.05, 0.30, raised))
	var fist := Vector3(side * lerpf(0.33, 0.27, raised), 0.945 + 0.195 * raised, -0.17 - 0.24 * raised)
	return Transform3D(turn, fist - turn * grip().origin)


func jolt() -> bool:
	knocks += 1
	SkillSounds.play(self, &"coin", global_position, -8.0, 0.6)
	return knocks > 1


func _taken() -> void:
	knocks = 0


func _land(speed: float, on_water: bool) -> void:
	if on_water:
		be_gone()
	elif speed < breaks_at:
		rest_here()
	else:
		_break()


func take_hit(_hit: Hit) -> StringName:
	_break()
	return &"clay"


func _break() -> void:
	SkillSounds.play(self, &"stones_fall", global_position, 0.0, 1.9, 0.7)
	SkillSounds.play(self, &"coin", global_position, -4.0, 0.7)
	var shards := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_msec()
	for i: int in 13:
		var a: float = TAU * i / 13.0 + rng.randf()
		var far: float = rng.randf_range(0.03, 0.42)
		var size: float = rng.randf_range(0.035, 0.085)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
		shards.box(Vector3(cos(a) * far, 0.018, sin(a) * far), Vector3(size, 0.009, size * rng.randf_range(0.5, 1.0)), BuildingParts.shade(CLAY, rng), turn)
	var heap := Node3D.new()
	get_parent().add_child(heap)
	heap.add_to_group(&"shards")
	heap.global_position = global_position
	BuildingParts.add_mesh(heap, shards)
	be_gone()


## Turned on the wheel: a smooth body, handle towards the holder, spout away.
static func _draw() -> Node3D:
	const RINGS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0, 0.048), Vector2(0.025, 0.066), Vector2(0.07, 0.084), Vector2(0.11, 0.087), Vector2(0.15, 0.076),
			Vector2(0.185, 0.054), Vector2(0.215, 0.044), Vector2(0.24, 0.047), Vector2(0.255, 0.053), Vector2(0.250, 0.046), Vector2(0.19, 0.036), Vector2(0.17, 0.0)]
	const SIDES: int = 24
	var turned := SurfaceTool.new()
	turned.begin(Mesh.PRIMITIVE_TRIANGLES)
	turned.set_smooth_group(1)
	var points: Array[PackedVector3Array] = []
	for ring: Vector2 in RINGS:
		var row := PackedVector3Array()
		for k: int in SIDES:
			var a: float = TAU * k / SIDES
			# The lip is drawn out into a spout.
			var lip: float = 1.0 + 0.45 * smoothstep(0.22, 0.255, ring.x) * pow(maxf(-cos(a), 0.0), 8.0)
			row.append(Vector3(sin(a) * ring.y, ring.x, cos(a) * ring.y * lip))
		points.append(row)
	for i: int in RINGS.size() - 1:
		for k: int in SIDES:
			var l: int = (k + 1) % SIDES
			for corner: Vector3 in [points[i][k], points[i + 1][k], points[i + 1][l], points[i][k], points[i + 1][l], points[i][l]]:
				turned.add_vertex(corner)
	turned.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.68, 0.40, 0.25)
	paint.roughness = 0.85
	paint.metallic_specular = 0.25
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var jug := MeshInstance3D.new()
	jug.mesh = turned.commit()
	jug.material_override = paint
	var loop := MeshSketch.new()
	var bow: Array[Vector3] = [Vector3(0, 0.235, 0.040), Vector3(0, 0.232, 0.090), Vector3(0, 0.205, 0.118), Vector3(0, 0.155, 0.125), Vector3(0, 0.110, 0.108), Vector3(0, 0.085, 0.078)]
	for i: int in bow.size() - 1:
		loop.stick(bow[i], bow[i + 1], 0.0115, 0.0115, 8, CLAY)
	var handle := MeshInstance3D.new()
	handle.mesh = loop.commit()
	handle.material_override = paint
	jug.add_child(handle)
	return jug


func is_brittle() -> bool:
	return true
