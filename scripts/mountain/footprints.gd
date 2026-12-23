extends MultiMeshInstance3D
## Remembers the player's last steps in snow. The oldest print is reused.

@export var print_count: int = 260
@export var print_size := Vector2(0.19, 0.38)
## Prints appear from this much snow on the ground, 0-1.
@export var needed_snow: float = 0.25

var _next: int = 0
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = preload("res://shaders/footprint.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	var quad := QuadMesh.new()
	quad.size = print_size
	quad.orientation = PlaneMesh.FACE_Y
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = print_count
	for i: int in print_count:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.DOWN * 500.0))
	for steps: Node in get_tree().get_nodes_in_group(&"footsteps"):
		steps.connect(&"stepped", _on_stepped)


func _process(_delta: float) -> void:
	_material.set_shader_parameter(&"fallen_snow", Weather.fallen_snow)


func _on_stepped(at: Vector3, forward: Vector3, left: bool, ground: String) -> void:
	if ground != "snow" or Weather.snow_cover_at(at.y) < needed_snow:
		return
	var normal: Vector3 = TerrainShape.shared().normal_at(at.x, at.z)
	var right: Vector3 = forward.cross(normal).normalized()
	var spot: Vector3 = at + right * (-0.13 if left else 0.13)
	spot.y = TerrainShape.shared().height_at(spot.x, spot.z)
	var turned := Basis(right, normal, right.cross(normal))
	multimesh.set_instance_transform(_next, Transform3D(turned, spot + normal * 0.025))
	multimesh.set_instance_custom_data(_next, Color(Weather.fallen_snow, 0, 0, 0))
	_next = (_next + 1) % print_count
