class_name FarGlow
extends MeshInstance3D
## The gleam of a small flame. Far away in the dark it stays a point of light that
## one can see; close by there is only a breath of it. Put it where the flame is.

## Never smaller than this share of the picture's height, and never smaller than this, metres.
@export var share: float = 0.050
@export var least: float = 0.5
@export var color := Color(1.0, 0.58, 0.24)
## Close by, and from FAR metres on: how bright.
@export var near_strength: float = 0.5
@export var far_strength: float = 4.0

const FAR: float = 40.0

var _paint := StandardMaterial3D.new()

static var _soft: GradientTexture2D


func _ready() -> void:
	if _soft == null:
		var falls := Gradient.new()
		falls.offsets = PackedFloat32Array([0.0, 0.14, 0.42, 1.0])
		falls.colors = PackedColorArray([Color.WHITE, Color(0.75, 0.75, 0.75), Color(0.13, 0.13, 0.13), Color.BLACK])
		_soft = GradientTexture2D.new()
		_soft.gradient = falls
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
	mesh = QuadMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_paint.billboard_keep_scale = true
	_paint.albedo_texture = _soft
	material_override = _paint


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return
	var far: float = camera.global_position.distance_to(global_position)
	var wide: float = maxf(far * share, least)
	global_basis = Basis.from_scale(Vector3.ONE * wide)
	# By day a flame is hardly seen.
	var dark: float = 1.0 - smoothstep(-6.0, 6.0, DayClock.sun_height())
	var bright: float = lerpf(near_strength, far_strength, smoothstep(6.0, FAR, far)) * dark
	_paint.albedo_color = Color(color.r * bright, color.g * bright, color.b * bright)
