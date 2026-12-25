class_name GhostSkier
extends Node3D
## One's own best run once more, as a figure of light that one can ski through.

const COLOR := Color(0.03, 0.16, 0.95)
@export var strength: float = 0.62
## Nearer to the player than this it fades, metres, so that it never hides the way.
@export var fades_within: float = 5.0

var run: RunLog

var _stuff := StandardMaterial3D.new()
var _upright := MeshInstance3D.new()
var _low := MeshInstance3D.new()
var _body := Node3D.new()


func _ready() -> void:
	_stuff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stuff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_stuff.albedo_color = Color(COLOR, strength)
	add_child(_body)
	for part: MeshInstance3D in [_upright, _low]:
		part.mesh = _draw(part == _low)
		part.material_override = _stuff
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(part)
	hide()


## A skier in a few round strokes, standing or in the egg. Looks along -z.
static func _draw(low: bool) -> ArrayMesh:
	var s := MeshSketch.new()
	var c := Color(1, 1, 1, 0)
	var hips := Vector3(0, 0.55, 0.28) if low else Vector3(0, 0.84, 0.10)
	var neck := Vector3(0, 0.88, -0.28) if low else Vector3(0, 1.36, -0.12)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.16, 0.08, 0.0)
		var knee := Vector3(side * 0.17, 0.48, -0.26) if low else Vector3(side * 0.16, 0.50, -0.14)
		s.stick(foot, knee, 0.065, 0.075, 8, c, true)
		s.stick(knee, hips + Vector3(side * 0.09, 0, 0), 0.080, 0.100, 8, c, true)
		var shoulder: Vector3 = neck + Vector3(side * 0.19, -0.06, 0.02)
		var elbow: Vector3 = Vector3(side * 0.22, 0.62, -0.42) if low else Vector3(side * 0.36, 1.08, -0.14)
		var hand: Vector3 = Vector3(side * 0.07, 0.80, -0.66) if low else Vector3(side * 0.34, 0.98, -0.44)
		s.stick(shoulder, elbow, 0.060, 0.050, 8, c, true)
		s.stick(elbow, hand, 0.050, 0.045, 8, c, true)
		s.box(Vector3(side * 0.16, 0.03, -0.10), Vector3(0.07, 0.025, 2.1), c)
	s.stick(hips, neck, 0.155, 0.175, 10, c, true)
	var head: Vector3 = neck + (Vector3(0, 0.12, -0.14) if low else Vector3(0, 0.20, -0.04))
	s.stick(head - Vector3(0, 0.11, 0), head + Vector3(0, 0.02, 0), 0.09, 0.135, 10, c)
	s.stick(head + Vector3(0, 0.02, 0), head + Vector3(0, 0.13, 0), 0.135, 0.07, 10, c, true)
	return s.commit()


func show_at(now: float, near: Vector3) -> void:
	var here: PackedFloat32Array = run.read(now) if run != null else PackedFloat32Array()
	visible = not here.is_empty()
	if not visible:
		return
	global_position = Vector3(here[0], here[1], here[2])
	rotation.y = here[3]
	_body.rotation.z = -here[4]
	_low.visible = here[5] > 0.5
	_upright.visible = not _low.visible
	_stuff.albedo_color.a = strength * smoothstep(1.0, fades_within, near.distance_to(global_position))
