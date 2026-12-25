class_name CameraHelp
extends Node
## Lends the player's own camera a picture for a moment: two who talk, a tree that
## falls. It glides there and back; mouse and stick always win, and so do the feet:
## nobody is steered by a picture.

## Seconds of the way back.
@export var back_seconds: float = 0.6
## Metres per second at which the player counts as walking.
@export var walks_from: float = 0.8

var _player: Player
var _rig: Node3D
var _frame := ViewFrame.new()
var _holds: bool = false
var _back: float = 0.0


func _init(player: Player) -> void:
	_player = player
	_rig = player.get_node(^"CameraRig")


## Call it once or in every picture. yaw and pitch as in CameraRig, radians.
func look(yaw: float, pitch: float, distance: float, aside: float, narrow: float = 0.0) -> void:
	if _walks():
		let_go()
		return
	_frame.narrow = narrow
	_frame.yaw = yaw
	_frame.pitch = pitch
	_frame.distance = distance
	_frame.aside = aside
	_holds = true
	_rig.set("frame", _frame)
	_rig.set("frame_soon", true)


func _walks() -> bool:
	return Vector2(_player.velocity.x, _player.velocity.z).length() > walks_from


func let_go() -> void:
	if _holds:
		_holds = false
		_back = back_seconds


## The frame itself turns into the usual view, so nothing jumps when it ends.
func _process(delta: float) -> void:
	if _holds and _walks():
		let_go()
	if _back <= 0.0:
		return
	_back -= delta
	if _rig.get("frame") != _frame:
		_back = 0.0
		return
	var share: float = 1.0 - exp(-7.0 * delta)
	_frame.yaw = _rig.get("yaw")
	_frame.pitch = _rig.get("pitch")
	_frame.distance = lerpf(_frame.distance, float(_rig.get("distance")), share)
	_frame.narrow = lerpf(_frame.narrow, 0.0, share)
	_frame.aside = lerpf(_frame.aside, float(_rig.get("shoulder_offset")), share)
	if _back <= 0.0:
		_rig.call("end_frame")


func _exit_tree() -> void:
	if is_instance_valid(_rig) and _rig.get("frame") == _frame:
		_rig.call("end_frame")
