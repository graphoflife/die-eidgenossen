extends Node
## Open tools/walk_while_opening.tscn and press F6, in a window or headless. Travels from the lab
## into the valley with the way forward held down all the time and jump pressed in the cloud: nothing
## happens before the cloud opens, then the traveller walks at once, on firm ground, looks around,
## and the camera stays behind them until the end without a jump.

@export var from: StringName = &"lab"
@export var goal: StringName = &"valley"

var _failures: int = 0
var _start := Vector3.INF
var _player: Player
var _clouds: CloudWay
var _awake_at: float = -1.0
var _moved_at: float = -1.0
var _seconds: float = 0.0
var _went_early: float = 0.0
var _under: float = 0.0
var _rose_early: float = 0.0
var _last_view := Transform3D.IDENTITY
var _seen: bool = false
var _step: float = 0.0
var _last_step: float = 0.0
var _behind: Array[float] = [INF, 0.0]
var _turned: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(from))
	await get_tree().create_timer(4.0).timeout
	Input.action_press(&"move_forward")
	await Journey.travel(goal)
	var went: float = _flat(_player.global_position - _start)
	print("   walks %.2f s after the opening began" % (_moved_at - _awake_at))
	_check(_went_early < 0.02 and _rose_early < 0.02, "nothing happens in the closed cloud: %.2f m gone, %.2f m up" % [_went_early, _rose_early])
	_check(_moved_at >= 0.0 and _moved_at - _awake_at < 0.35, "walks as soon as the cloud opens")
	_check(went > 1.5, "%.1f m when the cloud is gone" % went)
	_check(_under < 0.15 and _player.is_on_floor(), "on firm ground, at most %.2f m under it" % _under)
	_check(_turned, "looks around while it opens")
	_check(_behind[1] < 5.0, "the camera is %.1f to %.1f m behind" % _behind)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_last_step < 0.4 and _step < 2.0, "no jump of the view: at most %.2f m in one picture, %.2f m at the end" % [_step, _last_step])
	Input.action_release(&"move_forward")
	print("walk while opening test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _process(delta: float) -> void:
	_seconds += delta
	for child: Node in get_tree().root.get_children():
		if child is CloudWay:
			_clouds = child
	if not is_instance_valid(_clouds) or _clouds.loader.place == null or not _clouds.loader.place.is_inside_tree():
		if _seen and is_instance_valid(_player):
			_look_at_view()
		return
	if _player == null:
		_player = _clouds.loader.place.get_node_or_null(^"Player")
		return
	if not _player.is_inside_tree():
		return
	if _start == Vector3.INF:
		_start = _player.global_position
		Input.action_press(&"jump")
	var opening: bool = _clouds.loader.is_awake and _player.process_mode == Node.PROCESS_MODE_INHERIT
	if not opening:
		_went_early = maxf(_went_early, _flat(_player.global_position - _start))
		_rose_early = maxf(_rose_early, _player.global_position.y - _start.y)
		return
	if _awake_at < 0.0:
		_awake_at = _seconds
		Input.action_release(&"jump")
	if _moved_at < 0.0 and _flat(_player.global_position - _start) > 0.05:
		_moved_at = _seconds
	var at: Vector3 = _player.global_position
	_under = maxf(_under, TerrainShape.shared().height_at(at.x, at.z) - at.y)
	var rig: Node = _player.get_node(^"CameraRig")
	if _seconds - _awake_at > 0.8 and not _turned:
		var before: float = rig.get("yaw")
		var mouse := InputEventMouseMotion.new()
		mouse.screen_relative = Vector2(60, 0)
		rig.call("_unhandled_input", mouse)
		_turned = absf(float(rig.get("yaw")) - before) > 0.01 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	_look_at_view()


func _look_at_view() -> void:
	var view: Camera3D = get_viewport().get_camera_3d()
	if view == null:
		return
	if _seen:
		_last_step = view.global_position.distance_to(_last_view.origin)
		_step = maxf(_step, _last_step)
		var away: float = _flat(view.global_position - _player.global_position)
		_behind = [minf(_behind[0], away), maxf(_behind[1], away)]
	_seen = true
	_last_view = view.global_transform


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
