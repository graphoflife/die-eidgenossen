class_name RoofSmoke
extends MultiMeshInstance3D
## Smoke that seeps through the roof and bends with the wind.

const PUFFS: int = 26


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/smoke.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 50, 120))
	visibility_range_end = 450.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = PUFFS
	for i: int in PUFFS:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(float(i) / PUFFS, randf(), randf(), 0.0))
