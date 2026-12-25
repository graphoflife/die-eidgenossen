extends Node
## The start of the game: the menu stands at once over a calm, blurred picture of
## the same sunrise, and the living one comes out of it as soon as it is built.

@export var fade_seconds: float = 2.4

var menu: Menu
var stage := TitleStage.new()
var _still := TextureRect.new()
var _veil := ColorRect.new()


func _ready() -> void:
	Options.begin()
	Prompt.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/title_veil.gdshader")
	_veil.material = paint
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ground := Control.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.texture = preload("res://assets/title/dawn.png")
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.add_child(_still)
	ground.add_child(_veil)
	menu = Menu.new(ground)
	add_child(menu)
	menu.open(MainPage.new())
	stage.ready_to_show.connect(func() -> void:
		create_tween().tween_property(_still, ^"modulate:a", 0.0, fade_seconds).set_trans(Tween.TRANS_SINE))
	await get_tree().process_frame
	await get_tree().process_frame
	add_child(stage)


func _process(_delta: float) -> void:
	(_veil.material as ShaderMaterial).set_shader_parameter(&"size", _veil.size)
