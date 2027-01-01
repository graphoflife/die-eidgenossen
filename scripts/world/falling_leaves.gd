class_name FallingLeaves
extends MultiMeshInstance3D
## Leaves that drift down around the viewer in autumn, only near broad-leaved
## trees. The shader moves them; without autumn the node is hidden.

@export var leaves: int = 420
@export var leaves_on_low: int = 120


func _init(leaf_map: Texture2D) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/falling_leaf.gdshader")
	material.set_shader_parameter(&"leaf_map", leaf_map)
	DrawnGround.use(material, TerrainShape.shared())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1478
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = false
	var quad := QuadMesh.new()
	quad.material = material
	multimesh.mesh = quad
	multimesh.instance_count = leaves
	for i: int in leaves:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader puts the leaves around the viewer, wherever that is.
	custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)


func _ready() -> void:
	Season.changed.connect(_follow.unbind(1))
	Quality.changed.connect(_follow)
	_follow()


func _follow() -> void:
	visible = Season.current == &"autumn"
	multimesh.visible_instance_count = leaves_on_low if Quality.level == &"low" else leaves
