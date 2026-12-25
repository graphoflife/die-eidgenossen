class_name Egg
extends Carried
## Small, and the most delicate of all.


func _init() -> void:
	title = "egg"


func _ready() -> void:
	super()
	var shell := SphereMesh.new()
	shell.radius = 0.022
	shell.height = 0.058
	shell.radial_segments = 14
	shell.rings = 8
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.80, 0.62, 0.45)
	paint.roughness = 0.55
	shell.material = paint
	var body := MeshInstance3D.new()
	body.mesh = shell
	body.position.y = 0.022
	body.rotation.x = PI * 0.5
	add_child(body)


func grip() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.022, 0))


func place_in_hand(side: float, raised: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(side * 0.24, 1.05 + 0.25 * raised, -0.34 - 0.1 * raised))


func _land(speed: float, _on_water: bool) -> void:
	if speed < 0.8:
		rest_here()
		return
	SkillSounds.play(self, &"step_mud", global_position, -8.0, 1.7)
	be_gone()


func is_brittle() -> bool:
	return true
