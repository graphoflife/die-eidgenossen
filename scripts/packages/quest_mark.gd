class_name QuestMark
extends MeshInstance3D
## A small golden drop where a quest waits, only if its step asks for it. From
## afar it keeps its size in the picture, close by it fades.

@export var share: float = 0.025
@export var gone_at: float = 3.5
@export var full_at: float = 8.0

## () -> Vector3
var place: Callable

static var _shape: Mesh


func _ready() -> void:
	if _shape == null:
		var drop := CylinderMesh.new()
		drop.top_radius = 0.5
		drop.bottom_radius = 0.0
		drop.height = 1.3
		drop.radial_segments = 4
		drop.rings = 1
		_shape = drop
	mesh = _shape
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	paint.disable_fog = true
	paint.albedo_color = Ink.GOLD
	material_override = paint


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at: Vector3 = place.call()
	var far: float = camera.global_position.distance_to(at)
	var bob: float = 0.04 * sin(Time.get_ticks_msec() * 0.003)
	global_transform = Transform3D(Basis.from_scale(Vector3.ONE * maxf(far * share, 0.05)), at + Vector3.UP * (bob + far * share))
	var shown: float = smoothstep(gone_at, full_at, far)
	visible = shown > 0.01
	(material_override as StandardMaterial3D).albedo_color.a = shown * 0.92
