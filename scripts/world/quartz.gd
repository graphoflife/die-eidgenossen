class_name Quartz
extends RefCounted
## Crystals of clear quartz. All meshes have the radius 1 and stand on +y; the
## shader follows the light through them, so they may only be scaled evenly.

const LONG: Array[float] = [4.6, 6.4, 3.3]

static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _lock := Mutex.new()


## Six sides; three faces of the point are large and three small, as they grow.
static func mesh(kind: int) -> ArrayMesh:
	_lock.lock()
	var known: ArrayMesh = _meshes.get(kind)
	_lock.unlock()
	if known != null:
		return known
	var long: float = LONG[kind]
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.set_smooth_group(-1)
	# The point does not sit in the middle.
	var tip := Vector3(0.16 * (kind - 1), long, 0.12)
	for i: int in 6:
		var a := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		var b := Vector3(cos(TAU * (i + 1) / 6.0), 0, sin(TAU * (i + 1) / 6.0))
		var up_a: Vector3 = a + Vector3.UP * _edge(kind, i)
		var up_b: Vector3 = b + Vector3.UP * _edge(kind, (i + 1) % 6)
		for p: Vector3 in [a, b, up_b, a, up_b, up_a, up_a, up_b, tip]:
			lines.set_color(Color(p.y / long, 1.0, 0.0))
			lines.add_vertex(p)
	lines.generate_normals()
	var made: ArrayMesh = lines.commit()
	_lock.lock()
	_meshes[kind] = made
	_lock.unlock()
	return made


## Height at which an edge meets the point.
static func _edge(kind: int, i: int) -> float:
	return LONG[kind] - (1.75 if i % 2 == 0 else 1.05) - 0.2 * ((i + kind) % 3)


## mouth: direction to the light, in the world.
static func material(mouth: Vector3, inside: float) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.shader = preload("res://shaders/crystal.gdshader")
	it.set_shader_parameter(&"mouth", mouth)
	it.set_shader_parameter(&"inside", inside)
	return it


## A group on one foot: a large one and smaller ones that lean away from it.
static func cluster(size: float, many: int, look: ShaderMaterial, chance: RandomNumberGenerator) -> Node3D:
	var group := Node3D.new()
	for i: int in many:
		var one := MeshInstance3D.new()
		one.mesh = mesh(0 if i == 0 else chance.randi() % 3)
		one.material_override = look
		one.scale = Vector3.ONE * size * (1.0 if i == 0 else chance.randf_range(0.30, 0.62))
		var turn: float = TAU * i / maxi(many - 1, 1) + chance.randf_range(-0.5, 0.5)
		if i > 0:
			var aside := Vector3(cos(turn), 0, sin(turn))
			one.position = aside * size * chance.randf_range(0.8, 1.25)
			one.basis = Skill.pointing(Vector3.ZERO, (Vector3.UP + aside * chance.randf_range(0.25, 0.75)).normalized(), Vector3.FORWARD).basis * one.basis
		else:
			one.rotation.y = turn
		group.add_child(one)
	return group
