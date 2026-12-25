class_name LandscapeTitle
extends CanvasLayer
## The name of a landscape, for a moment at the beginning, and the short dark
## when the light changes. After that the screen stays empty.

@export var wait: float = 0.8
@export var fade_in: float = 1.6
@export var stay: float = 3.6
@export var fade_out: float = 2.4
@export var margin := Vector2(110.0, 96.0)

var _words := VBoxContainer.new()
var _dark := ColorRect.new()


func _ready() -> void:
	layer = 20
	_dark.color = Ink.DARK
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	add_child(_dark)
	_words.position = margin
	_words.modulate.a = 0.0
	_words.add_theme_constant_override(&"separation", 2)
	add_child(_words)
	_words.draw.connect(func() -> void:
		_words.draw_style_box(Ink.breath_box(0.14), Rect2(Vector2.ZERO, _words.size).grow(76.0)))


func show_words(title: String, under: String) -> void:
	for line: Array in [[title, 50, Ink.PAPER], [under, 24, Ink.SOFT]]:
		if line[0] == "":
			continue
		var label: Label = Ink.over_picture(Ink.label(line[0], roundi(line[1] * Options.text_scale()), line[2], &"light" if line[1] > 30 else &"plain"))
		_words.add_child(label)
	var fade: Tween = create_tween()
	fade.tween_interval(wait)
	fade.tween_property(_words, ^"modulate:a", 1.0, fade_in).set_trans(Tween.TRANS_SINE)
	fade.tween_interval(stay)
	fade.tween_property(_words, ^"modulate:a", 0.0, fade_out).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(_words.queue_free)


func go_dark(seconds: float) -> void:
	await create_tween().tween_property(_dark, ^"modulate:a", 1.0, seconds).finished


func go_bright(seconds: float) -> void:
	await create_tween().tween_property(_dark, ^"modulate:a", 0.0, seconds).finished
