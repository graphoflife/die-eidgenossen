class_name PeakMarks
extends CanvasLayer
## For checking a bench: a thin line from the horizon up to the height at which
## each peak of the card was calculated, with its name. Only tools use it.

const FAR: float = 50000.0
const COLOR := Color(1.0, 0.25, 0.1)

var _sheet := Control.new()
var _peaks: Array


func _init() -> void:
	var shape: BenchShape = TerrainShape.shared()
	_peaks = shape.card.each("peaks")
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.draw.connect(_draw_marks)
	add_child(_sheet)


func _process(_delta: float) -> void:
	_sheet.queue_redraw()


func _draw_marks() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for peak: Array in _peaks:
		var way: Vector2 = BenchCard.towards(peak[1])
		var level: Vector3 = camera.global_position + Vector3(way.x, 0.0, way.y) * FAR
		if camera.is_position_behind(level):
			continue
		var top: Vector2 = camera.unproject_position(level + Vector3.UP * FAR * tan(deg_to_rad(peak[2])))
		_sheet.draw_line(camera.unproject_position(level), top, COLOR, 1.5)
		_sheet.draw_line(top - Vector2(14, 0), top + Vector2(14, 0), COLOR, 1.5)
		_sheet.draw_string(ThemeDB.fallback_font, top + Vector2(-40, -10), peak[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR)
