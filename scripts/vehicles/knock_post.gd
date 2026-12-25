class_name KnockPost
extends StaticBody3D
## A light post that flies away when anything meets it: car, horse, sword.

const GRAVITY: float = 14.0

var _flies := Vector3.ZERO
var _turns := Vector3.ZERO
var _loose: bool = false
var _high: float


func _init(high: float = 0.9) -> void:
	_high = high
	var form := CylinderShape3D.new()
	form.radius = 0.16
	form.height = high
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position.y = high * 0.5
	add_child(shape)
	for part: Array in [[0.0, 0.34, LabParts.ACCENT], [0.34, 0.66, LabParts.WHITE], [0.66, 1.0, LabParts.ACCENT]]:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = lerpf(0.17, 0.05, part[0])
		mesh.top_radius = lerpf(0.17, 0.05, part[1])
		mesh.height = high * (part[1] - part[0])
		var made := MeshInstance3D.new()
		made.mesh = mesh
		made.material_override = LabParts.material(part[2])
		made.position.y = high * (part[0] + part[1]) * 0.5
		add_child(made)
	set_process(false)


func take_hit(hit: Hit) -> StringName:
	if _loose:
		return Hit.MISSED
	_loose = true
	# Whoever comes after it drives through.
	set_deferred(&"collision_layer", 0)
	_flies = hit.way * (3.0 + 2.6 * hit.push + hit.strength) + Vector3.UP * (2.5 + hit.push * 1.1)
	_turns = Vector3(randf_range(-9, 9), randf_range(-3, 3), randf_range(-9, 9))
	SkillSounds.play(self, &"car_bump", global_position, -10.0, 1.7)
	set_process(true)
	return Hit.SILENT


func _process(delta: float) -> void:
	_flies.y -= GRAVITY * delta
	global_position += _flies * delta
	global_basis = (Basis.from_euler(_turns * delta) * global_basis).orthonormalized()
	var floor_high: float = TerrainShape.shared().height_at(global_position.x, global_position.z) + 0.14
	if global_position.y < floor_high:
		global_position.y = floor_high
		_flies = Vector3(_flies.x * 0.55, -_flies.y * 0.35, _flies.z * 0.55)
		_turns *= 0.55
		if _flies.length() < 0.8:
			# It lies.
			var along: Vector3 = Vector3(global_basis.y.x, 0, global_basis.y.z)
			if along.length() > 0.1:
				global_basis = Basis(Quaternion(Vector3.UP, along.normalized()))
			set_process(false)
