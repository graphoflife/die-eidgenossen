class_name HuntHud
extends CanvasLayer
## A thin arc above the animal: how sure it is that somebody is there.
## Seen only while it is uneasy; the lifted head says the same.

const INK := Color(0.97, 0.93, 0.82, 0.85)
const WARM := Color(0.98, 0.45, 0.18, 0.95)
const SHADOW := Color(0, 0, 0, 0.40)

@export var seen_until: float = 90.0

var quarry: Quarry
var _sheet := Control.new()


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)


func _process(_delta: float) -> void:
	_sheet.queue_redraw()


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(quarry) or quarry.struck != null:
		return
	var much: float = quarry.unease()
	var animal: Animal = quarry.most_uneasy()
	if animal == null or much < 0.05:
		return
	var head: Vector3 = animal.at + Vector3.UP * (quarry.eye_height + 0.35)
	if camera.is_position_behind(head) or camera.global_position.distance_to(head) > seen_until:
		return
	var at: Vector2 = camera.unproject_position(head)
	const FROM: float = -PI * 0.85
	const WIDE: float = PI * 0.70
	_sheet.draw_arc(at, 20.0, FROM, FROM + WIDE, 24, SHADOW, 6.0, true)
	_sheet.draw_arc(at, 20.0, FROM, FROM + WIDE * much, 24, INK.lerp(WARM, smoothstep(0.3, 0.9, much)), 3.0, true)
