class_name LoosePiece
extends RigidBody3D
## A piece of wood, a stone or a crystal that jumps out of something broken,
## tumbles, comes to rest and can be picked up. Rubble vanishes after a while.

const RUBBLE_STAYS: float = 7.0
## Nothing can be picked up while it still flies, seconds.
const FLIES: float = 0.7

## What it is in the pockets, empty = rubble.
var id: StringName = &""
var _age: float = 0.0
var _spot: Interactable


func _init() -> void:
	mass = 6.0
	add_to_group(Blast.LOOSE)
	# Nobody stumbles over it.
	collision_layer = 0
	collision_mask = 1
	angular_damp = 3.0
	linear_damp = 0.5


static func wood(radius: float, long: float, kind: String) -> LoosePiece:
	var it := LoosePiece.new()
	it.id = &"wood"
	var sketch := MeshSketch.new()
	sketch.cut_log(Vector3(0, -long * 0.5, 0), Vector3(0, long * 0.5, 0), radius, Color(0.62, 0.60, 0.55, 0.0) if kind == "birch" else BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	BuildingParts.add_mesh(it, sketch)
	var form := CylinderShape3D.new()
	form.radius = radius
	form.height = long
	it._set_form(form)
	it._offer("Pick up the wood")
	return it


static func stone(kind: RockShapes.Kind, number: int, size: float, luck: float) -> LoosePiece:
	var it := LoosePiece.new()
	var picture: MultiMeshInstance3D = WorkRock.draw(RockShapes.mesh(kind, number, 1), true, luck)
	picture.scale = Vector3.ONE * size
	it.add_child(picture)
	var form := SphereShape3D.new()
	form.radius = size * 0.6
	it._set_form(form)
	return it


## A bent piece of a broken vessel, size = its length.
static func shard(size: float, color: Color) -> LoosePiece:
	var it := LoosePiece.new()
	it.mass = 0.3
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = size * 0.5
	var edge: Array[Vector3] = []
	for i: int in 5:
		var turn: float = TAU * (i + randf_range(-0.3, 0.3)) / 5.0
		var far: float = half * randf_range(0.65, 1.15)
		edge.append(Vector3(cos(turn) * far, -0.35 * far * far / half, sin(turn) * far))
	for i: int in 5:
		for p: Vector3 in [Vector3.ZERO, edge[i], edge[(i + 1) % 5]]:
			lines.add_vertex(p)
	lines.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.85
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var picture := MeshInstance3D.new()
	picture.mesh = lines.commit()
	picture.material_override = paint
	it.add_child(picture)
	var form := SphereShape3D.new()
	form.radius = size * 0.2
	it._set_form(form)
	return it


static func crystal(size: float) -> LoosePiece:
	var it := LoosePiece.new()
	it.id = &"crystal"
	var chance := RandomNumberGenerator.new()
	chance.randomize()
	it.add_child(Quartz.cluster(size, 4, Quartz.material(Vector3.UP, 0.0), chance))
	var form := SphereShape3D.new()
	form.radius = size * 1.6
	it._set_form(form)
	it._offer("Take the crystal")
	return it


func _set_form(form: Shape3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = form
	add_child(node)


func _offer(text: String) -> void:
	_spot = Interactable.new()
	_spot.text = text
	_spot.radius = 1.9
	_spot.enabled = false
	_spot.used.connect(_pick_up)
	add_child(_spot)


func fling(speed: Vector3) -> void:
	linear_velocity = speed
	angular_velocity = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 5.0


func _physics_process(delta: float) -> void:
	_age += delta
	var ground: float = TerrainShape.shared().height_at(global_position.x, global_position.z)
	if global_position.y < ground - 0.5:
		global_position.y = ground + 0.2
		linear_velocity = Vector3.ZERO
	if _spot != null:
		_spot.enabled = _age > FLIES
	elif _age > RUBBLE_STAYS:
		set_physics_process(false)
		freeze = true
		var sink: Tween = create_tween()
		sink.tween_property(self, "position:y", position.y - 0.6, 1.5)
		sink.tween_callback(queue_free)


## Something that flies past may take it along.
func can_be_fetched() -> bool:
	return id != &"" and _age > FLIES and not freeze and not is_queued_for_deletion()


func be_fetched() -> void:
	set_physics_process(false)
	freeze = true
	_spot.enabled = false


func pick_up() -> void:
	_pick_up()


func _pick_up() -> void:
	Pockets.add(id)
	SkillSounds.play(self, &"arms/clack" if id == &"wood" else &"clay_clink", global_position, -4.0, 1.3)
	queue_free()
