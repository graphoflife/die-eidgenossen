class_name GameName
extends Control
## The name of the game on the title: large, pale like the sky after a flash
## above and warm like the fire below, with a stroke of the pen that fades out.

const FIRST: String = "Game of the"
const SECOND: String = "Alps"
const FIRST_SIZE: int = 52
const SECOND_SIZE: int = 176
const TALL: float = 286.0

@export var above := Color(0.985, 0.955, 0.890)
@export var below := Color(0.985, 0.640, 0.270)


func _ready() -> void:
	custom_minimum_size = Vector2(0, TALL)
	mouse_filter = MOUSE_FILTER_IGNORE
	_line(FIRST, FIRST_SIZE, Vector2(2, 0))
	_line(SECOND, SECOND_SIZE, Vector2(-4, 30))


## Twice: a wide soft shadow, and the letters with their glow of the fire.
func _line(text: String, big: int, at: Vector2) -> void:
	var shadow: Label = _letters(text, big, at)
	shadow.add_theme_color_override(&"font_color", Color.TRANSPARENT)
	shadow.add_theme_color_override(&"font_shadow_color", Color(0.02, 0.02, 0.06, 0.16))
	shadow.add_theme_constant_override(&"shadow_outline_size", roundi(big * 0.16))
	shadow.add_theme_constant_override(&"shadow_offset_x", 0)
	shadow.add_theme_constant_override(&"shadow_offset_y", 3)
	var letters: Label = _letters(text, big, at)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/title_letters.gdshader")
	paint.set_shader_parameter(&"above", above)
	paint.set_shader_parameter(&"below", below)
	paint.set_shader_parameter(&"from_to", Vector2(0.38, 1.08) * big)
	letters.material = paint


func _letters(text: String, big: int, at: Vector2) -> Label:
	var made: Label = Ink.label(text, big, Color.WHITE, &"title")
	made.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	made.position = at
	add_child(made)
	return made


func _draw() -> void:
	const LONG: float = 660.0
	var y: float = TALL - 14.0
	draw_polygon(PackedVector2Array([Vector2(2, y - 1.5), Vector2(LONG, y - 0.3), Vector2(LONG, y + 0.3), Vector2(2, y + 1.5)]),
		PackedColorArray([below, Color(below, 0.0), Color(below, 0.0), below]))
