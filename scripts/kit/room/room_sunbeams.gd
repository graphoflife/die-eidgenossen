class_name RoomSunbeams
extends Node3D
## Beams of sun with dust in them behind the windows the sun really shines into.
## The bright patches on the floor are real sunlight; the glass throws no shadow.

const SHADER: Shader = preload("res://shaders/sunbeam.gdshader")
const SEEN_FROM: float = 22.0
## Sheets that stand upright in a window, and lying ones.
const UPRIGHT: int = 4
const LYING: int = 3

var brightness: float = 1.0

var _beams: Array[Dictionary] = []    ## material, out (house), middle (house), lit
var _next: int = 0


## holes as seen from outside, turn = direction of the wall, out = inner face of it.
func add_wall(holes: Array, turn: Basis, out: float) -> void:
	for hole: WallHole in holes:
		if hole.y < 0.5:
			continue
		var sheets := SurfaceTool.new()
		sheets.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in UPRIGHT:
			var x: float = lerpf(hole.left(), hole.right(), (i + 0.5) / UPRIGHT)
			_sheet(sheets, turn * Vector3(x, hole.y, out), turn * Vector3(x, hole.top(), out))
		for i: int in LYING:
			var y: float = lerpf(hole.y, hole.top(), (i + 0.5) / LYING)
			_sheet(sheets, turn * Vector3(hole.left(), y, out), turn * Vector3(hole.right(), y, out))
		var instance := MeshInstance3D.new()
		instance.mesh = sheets.commit()
		var material := ShaderMaterial.new()
		material.shader = SHADER
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = SEEN_FROM
		instance.extra_cull_margin = 6.0
		instance.visible = false
		add_child(instance)
		_beams.append({"shown": instance, "material": material, "out": turn.z, "middle": turn * Vector3(hole.x, hole.y + hole.h * 0.5, out), "free": false, "now": 0.0})


static func _sheet(sheets: SurfaceTool, a: Vector3, b: Vector3) -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		sheets.set_uv(corner)
		sheets.add_vertex(a.lerp(b, corner.x))


func _physics_process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _beams.is_empty() or camera.global_position.distance_to(global_position) > SEEN_FROM:
		return
	var sun: Vector3 = SunPath.sun(DayClock.hours)
	var inside: Vector3 = global_basis.inverse() * sun
	var clear: float = 1.0 - smoothstep(0.35, 0.8, Weather.current.cloud_cover)
	# One window after the other asks whether anything stands before the sun.
	_next = (_next + 1) % _beams.size()
	var asked: Dictionary = _beams[_next]
	if inside.dot(asked.out) > 0.1:
		var from: Vector3 = to_global((asked.middle as Vector3) + (asked.out as Vector3) * 0.9)
		asked.free = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + sun * 300.0)).is_empty()
	for one: Dictionary in _beams:
		var meets: float = smoothstep(0.08, 0.4, inside.dot(one.out)) * smoothstep(0.05, 0.2, sun.y)
		one.now = move_toward(one.now, meets * clear * brightness if one.free else 0.0, delta * 1.5)
		var shown: MeshInstance3D = one.shown
		shown.visible = one.now > 0.01
		if shown.visible:
			var material: ShaderMaterial = one.material
			material.set_shader_parameter(&"beam", -inside)
			material.set_shader_parameter(&"strength", one.now)
