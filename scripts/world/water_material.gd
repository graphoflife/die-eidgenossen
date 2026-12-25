class_name WaterMaterial
extends ShaderMaterial
## The water shader with its patterns. One instance per place, shared by all
## water there. Follows the graphics level.

const WAVES: Texture2D = preload("res://assets/textures/water_waves.png")
const MARKS: Texture2D = preload("res://assets/textures/water_marks.png")
## Steps when searching the picture for reflections.
const MIRROR_STEPS: Dictionary = {&"low": 12, &"medium": 17, &"high": 22, &"very_high": 22}


func _init() -> void:
	shader = preload("res://shaders/water.gdshader")
	set_shader_parameter(&"wave_tex", WAVES)
	set_shader_parameter(&"small_wave_tex", WAVES)
	set_shader_parameter(&"mark_tex", MARKS)
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	set_shader_parameter(&"reflection_steps", MIRROR_STEPS[Quality.level])
