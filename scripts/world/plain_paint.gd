class_name PlainPaint
extends RefCounted
## Materials of one colour that are lit like the rest of our world. The plain
## StandardMaterial3D turns blue in the shade.


## color as a painter names it (sRGB).
static func paint(color: Color, rough: float = 0.8, shine: float = 0.3) -> ShaderMaterial:
	return _make(preload("res://shaders/plain.gdshader"), color, rough, shine)


static func _make(shader: Shader, color: Color, rough: float, shine: float) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.shader = shader
	it.set_shader_parameter(&"paint", color)
	it.set_shader_parameter(&"rough", rough)
	it.set_shader_parameter(&"shine", shine)
	return it
