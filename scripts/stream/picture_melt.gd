class_name PictureMelt
extends CanvasLayer
## The last picture melts away over whatever is shown from now on, which already moves.
## The copy stays on the graphics card: reading it back would stop the picture.

## Below everything written on the screen.
const UNDER_ALL: int = -100

var _seconds: float
var _copy: RID
var _shown: TextureRect


## Call it before the next picture is drawn. Without a window it does nothing.
static func begin(viewport: Viewport, seconds: float) -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null or seconds <= 0.0:
		return
	var melt := PictureMelt.new()
	melt._seconds = seconds
	melt._shown = TextureRect.new()
	melt._copy_from(RenderingServer.texture_get_rd_texture(viewport.get_texture().get_rid()))
	if melt._copy.is_valid():
		viewport.add_child(melt)
	else:
		melt._shown.free()
		melt.free()


func _init() -> void:
	layer = UNDER_ALL
	process_mode = Node.PROCESS_MODE_ALWAYS


func _copy_from(picture: RID) -> void:
	var card: RenderingDevice = RenderingServer.get_rendering_device()
	if not picture.is_valid():
		return
	var format: RDTextureFormat = card.texture_get_format(picture)
	if format.usage_bits & RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT == 0:
		return
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_copy = card.texture_create(format, RDTextureView.new())
	card.texture_copy(picture, _copy, Vector3.ZERO, Vector3.ZERO, Vector3(format.width, format.height, 1), 0, 0, 0, 0)
	var texture := Texture2DRD.new()
	texture.texture_rd_rid = _copy
	_shown.texture = texture


func _ready() -> void:
	add_child(_shown)
	_shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The alpha of a 3D picture means nothing.
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/picture_melt.gdshader")
	_shown.material = paint
	var fade: Tween = create_tween()
	fade.tween_method(func(share: float) -> void: paint.set_shader_parameter(&"share", share), 1.0, 0.0, _seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_callback(queue_free)


func _exit_tree() -> void:
	(_shown.texture as Texture2DRD).texture_rd_rid = RID()
	RenderingServer.get_rendering_device().free_rid(_copy)
