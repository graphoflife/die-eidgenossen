class_name WaterMaterial
extends ShaderMaterial
## The water shader with its patterns. One instance per place, shared by all
## water there. Follows the graphics level.

const WAVES: Texture2D = preload("res://assets/textures/water_waves.png")
const MARKS: Texture2D = preload("res://assets/textures/water_marks.png")
## Steps when searching the picture for reflections.
const LAND_STEPS: Dictionary = {&"low": 9, &"medium": 13, &"high": 18, &"very_high": 22}  ## the same for mountains out of the maps
const MIRROR_STEPS: Dictionary = {&"low": 12, &"medium": 17, &"high": 22, &"very_high": 22}


func _init() -> void:
	shader = preload("res://shaders/water.gdshader")
	give_patterns(self)
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	set_shader_parameter(&"reflection_steps", MIRROR_STEPS[Quality.level])
	give_steps(self)


## What every shader needs that includes water_look.gdshaderinc.
static func give_patterns(to: ShaderMaterial) -> void:
	to.set_shader_parameter(&"wave_tex", WAVES)
	to.set_shader_parameter(&"small_wave_tex", WAVES)
	to.set_shader_parameter(&"mark_tex", MARKS)


static func give_steps(to: ShaderMaterial) -> void:
	to.set_shader_parameter(&"land_steps", LAND_STEPS[Quality.level])


## The air of the place and the colours of its lake.
static func give_place(to: ShaderMaterial, shape: TrueShape) -> void:
	var air: Dictionary = shape.air()
	to.set_shader_parameter(&"air_share", air.get(&"share", 1.0))
	to.set_shader_parameter(&"air_thins_over", air.get(&"thins_over", 1000000.0))
	to.set_shader_parameter(&"wave_zero", shape.pattern_zero())
	to.set_shader_parameter(&"tree_line", shape.tree_line)
	if shape.summer_snow > 0.0:
		to.set_shader_parameter(&"snow_lines", Vector4(395.0, shape.summer_snow, minf(shape.summer_snow, 680.0), 330.0))
	for id: StringName in shape.water_look:
		to.set_shader_parameter(id, shape.water_look[id])
