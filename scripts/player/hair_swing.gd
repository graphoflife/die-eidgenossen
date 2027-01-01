class_name HairSwing
extends RefCounted
## Long hair, braids and tails swing behind the head as one soft whole: a weight on a spring,
## measured at the head. The shader of the hair moves the ends most.

## Swings to and fro per second, and how fast it calms down (1 = no swing at all).
const PACE: float = 2.0
const CALM: float = 0.32
## How far it lags behind per metre a second of the head: sideways, up and down, to the back.
const LAG := Vector3(0.018, 0.030, 0.016)
## Never further than this, metres.
const MOST := Vector3(0.030, 0.035, 0.085)
## Beyond this pace of the head somebody was put elsewhere, metres a second.
const JUMP: float = 60.0
const STEP: float = 1.0 / 60.0

var _at := Vector3.ZERO
var _pace := Vector3.ZERO
var _head := Vector3.INF


func advance(bones: Skeleton3D, hair: MeshInstance3D, delta: float) -> void:
	if delta <= 0.0:
		return
	var head: Vector3 = bones.global_transform * bones.get_bone_global_pose(FigureRig.HEAD).origin
	var moved: Vector3 = (head - _head) / delta if _head.is_finite() else Vector3.ZERO
	_head = head
	if moved.length() > JUMP:
		moved = Vector3.ZERO
	moved = bones.global_basis.orthonormalized().inverse() * moved
	var wanted: Vector3 = (-moved * LAG).clamp(-MOST, MOST)
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var step: float = minf(left, STEP)
		left -= step
		_pace += ((wanted - _at) * pow(TAU * PACE, 2.0) - _pace * 2.0 * CALM * TAU * PACE) * step
		_at += _pace * step
	_at = _at.clamp(-MOST, MOST)
	# Never into the back.
	hair.set_instance_shader_parameter(&"hair_swing", Vector3(_at.x, _at.y, maxf(_at.z, 0.0)))
