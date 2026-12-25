class_name Hop
extends Node
## A journey inside the place where one is: the camera rises from the traveller,
## crosses the land and sinks to them again. Nothing has to be loaded.

@export var seconds: float = 3.4
## Long ways take up to so many seconds more.
@export var longer: float = 2.4
## How high the camera rises, times the distance, and its limits in metres.
@export var high_share: float = 0.55
@export var lowest: float = 45.0
@export var highest: float = 700.0
@export var look_down_deg: float = 42.0

var _camera := Camera3D.new()


## arrive: puts the player there, called when the camera is highest.
func fly(player: Player, arrive: Callable) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_camera)
	var eye: Camera3D = Flight._eye_of(player)
	var from: Transform3D = eye.global_transform
	_camera.fov = eye.fov
	_camera.far = eye.far
	_camera.global_transform = from
	_camera.make_current()
	Prompt.visible = false
	# The land is asked where they will stand before the camera sets off.
	player.led = Vector3.ZERO
	var to: Vector3 = arrive.call(false)
	var way: Vector3 = to - from.origin
	var high: float = clampf(way.length() * high_share, lowest, highest)
	var lasts: float = seconds + longer * smoothstep(100.0, 1200.0, way.length())
	var turn_above := Basis.from_euler(Vector3(-deg_to_rad(look_down_deg), atan2(-way.x, -way.z), 0.0))
	var top_from: Vector3 = from.origin + Vector3.UP * high
	var gone: float = 0.0
	var is_there: bool = false
	while gone < lasts:
		await get_tree().process_frame
		gone += minf(get_process_delta_time(), 0.05)
		var t: float = gone / lasts
		if t >= 0.5 and not is_there:
			is_there = true
			arrive.call(true)
		var end: Transform3D = eye.global_transform if is_there else Transform3D(from.basis, to)
		var over: float = Flight._ease(clampf((t - 0.12) / 0.76, 0.0, 1.0))
		var up: float = sin(PI * t) * sin(PI * t)
		var top: Vector3 = top_from.lerp(end.origin + Vector3.UP * high, over)
		var at: Vector3 = from.origin.lerp(end.origin, over)
		at.y = lerpf(at.y, top.y, up)
		at.y = maxf(at.y, TerrainShape.shared().height_at(at.x, at.z) + 1.0 + 20.0 * up) if up > 0.01 else at.y
		var side: Basis = from.basis if not is_there else end.basis
		_camera.global_transform = Transform3D(Basis(side.get_rotation_quaternion().slerp(turn_above.get_rotation_quaternion(), smoothstep(0.0, 0.8, up))), at)
		if not _camera.current:
			_camera.make_current()
	eye.make_current()
	Prompt.visible = true
