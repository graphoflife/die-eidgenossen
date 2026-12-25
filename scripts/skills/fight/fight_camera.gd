class_name FightCamera
extends RefCounted
## Keeps the opponent beside the player's shoulder in the picture, two of them
## in the frame together. Mouse and stick still move it a little.

@export var aside_deg: float = 38.0
@export var pitch: float = -0.25
## With several around the own back must not hide them.
@export var pitch_many: float = -0.40
@export var further: float = 0.10
@export var further_for_two: float = 0.35
## How firmly it turns to the opponent, per second.
@export var turns: float = 5.5
@export var turns_in_a_roll: float = 2.5
## Without a lock: at least so far beside the own back while blows are dealt,
## as long as nobody has turned the view for a moment, seconds.
@export var clear_deg: float = 27.0
@export var clear_pitch: float = -0.21
@export var clear_turns: float = 4.5
@export var hands_off: float = 0.35
## Beyond this distance the camera is free again.
@export var lets_go: float = 10.0

var _rig: Node3D
var _far: float = 0.0


func _init(rig: Node3D) -> void:
	_rig = rig


## Returns true while it holds the target.
func follow(player: Player, target: Vector3, others: Array[Vector3], delta: float) -> bool:
	var to: Vector3 = target - player.global_position
	var holds: bool = target != Vector3.INF and Vector2(to.x, to.z).length() < lets_go
	_far = lerpf(_far, (further_for_two if others.size() > 1 else further) if holds else 0.0, 1.0 - exp(-4.0 * delta))
	_rig.set("extra_distance", _far)
	if not holds:
		return false
	var yaw: float = atan2(-to.x, -to.z)
	if others.size() > 1:
		# Between both, but the target counts more.
		for other: Vector3 in others:
			var there: Vector3 = other - player.global_position
			yaw += clampf(angle_difference(yaw, atan2(-there.x, -there.z)), -1.2, 1.2) * 0.30
	var close: float = smoothstep(4.5, 1.6, Vector2(to.x, to.z).length())
	yaw += deg_to_rad(aside_deg) * lerpf(0.35, 1.0, close)
	var how: float = turns_in_a_roll if player.moves.busy() else turns
	_rig.set("yaw", lerp_angle(float(_rig.get("yaw")), yaw, 1.0 - exp(-how * delta)))
	_rig.set("pitch", lerpf(float(_rig.get("pitch")), pitch_many if others.size() > 1 else pitch, 1.0 - exp(-3.0 * delta)))
	return true


## Swings gently aside until the one who is struck is no longer hidden. Who
## looks from the other side already is left alone.
func clear_view(player: Player, target: Vector3, delta: float, many: bool = false) -> void:
	if float(_rig.get("idle")) < hands_off or player.other_way != null:
		return
	var to: Vector3 = target - player.global_position
	var yaw: float = float(_rig.get("yaw"))
	var off: float = angle_difference(atan2(-to.x, -to.z), yaw)
	var least: float = deg_to_rad(clear_deg)
	if off < least and off > -least * 1.6:
		_rig.set("yaw", yaw + (least - off) * (1.0 - exp(-clear_turns * delta)))
	var now: float = float(_rig.get("pitch"))
	var down: float = pitch_many if many else clear_pitch
	if now > down:
		_rig.set("pitch", lerpf(now, down, 1.0 - exp(-3.0 * delta)))


func let_go() -> void:
	_rig.set("extra_distance", 0.0)
