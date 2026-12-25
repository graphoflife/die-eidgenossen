class_name ViewFrame
extends RefCounted
## Looks for a beautiful picture with a resting person in it: free sight for
## the camera, a wide land behind, low sun from the side, the person looking
## into the picture. CameraRig glides there; the mouse always wins.

const OFFSETS: Array[float] = [0.42, -0.42, 0.78, -0.78, 1.25, -1.25, 1.8, -1.8, 2.45, -2.45]
const DISTANCES: Array[float] = [4.6, 3.3]
## Sight further than this counts as wide, metres.
const WIDE: float = 500.0
const LEAST_ROOM: float = 1.7

var yaw: float = 0.0
var pitch: float = -0.1
var distance: float = 3.6
var aside: float = 0.8
## Degrees taken from the field of view, to come nearer to a face.
var narrow: float = 0.0
var worth: float = -INF


## head: the middle of the interest. view: where the person looks, level.
## before: the picture seen last, so that the next one differs; may be null.
static func find(player: Player, head: Vector3, view: Vector3, fire: Node3D, before: ViewFrame) -> ViewFrame:
	var best := ViewFrame.new()
	var body: float = atan2(-view.x, -view.z)
	var sun: Vector3 = SunPath.sun(DayClock.hours)
	var low_sun: float = smoothstep(-6.0, 3.0, DayClock.sun_height()) * smoothstep(34.0, 12.0, DayClock.sun_height())
	for offset: float in OFFSETS:
		for far: float in DISTANCES:
			var frame := ViewFrame.new()
			frame.yaw = wrapf(body + offset, -PI, PI)
			frame.distance = far
			frame.pitch = -0.13 if absf(offset) < 1.0 else -0.07
			var across := Vector3(cos(frame.yaw), 0, -sin(frame.yaw))
			frame.aside = 0.24 * far * signf(view.dot(across))
			frame.worth = frame._judge(player, head, view, fire, sun, low_sun, absf(offset))
			if before != null and absf(wrapf(before.yaw - frame.yaw, -PI, PI)) < 0.3:
				frame.worth -= 0.9
			if frame.worth > best.worth:
				best = frame
	return best


func looks() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD


func _judge(player: Player, head: Vector3, view: Vector3, fire: Node3D, sun: Vector3, low_sun: float, offset: float) -> float:
	var shape: TerrainShape = TerrainShape.shared()
	var turn := Basis.from_euler(Vector3(pitch, yaw, 0))
	var from: Vector3 = head + turn.x * aside
	var camera: Vector3 = from + turn.z * distance
	var room: float = _free(player, head, from) * _free(player, from, camera)
	if room * distance < LEAST_ROOM:
		return -10.0
	var result: float = 2.2 * room
	result -= 3.0 * smoothstep(0.5, 0.1, camera.y - shape.height_at(camera.x, camera.z))
	var look: Vector3 = looks()
	var level := Vector3(look.x, 0, look.z).normalized()
	result += 1.5 * sight(shape, camera, level) / WIDE
	if fire != null:
		# Faces in the light of the fire, and the fire itself.
		var to: Vector3 = fire.global_position - camera
		result += 1.1 * smoothstep(0.75, 0.95, Vector3(to.x, 0, to.z).normalized().dot(level)) + 0.7 * smoothstep(0.6, 1.4, offset)
	else:
		# What the person sees counts most.
		result += 1.2 * maxf(level.dot(view), 0.0)
	var flat_sun := Vector3(sun.x, 0, sun.z).normalized()
	var angle: float = level.angle_to(flat_sun)
	result += low_sun * 1.3 * smoothstep(0.25, 0.6, angle) * smoothstep(1.7, 1.0, angle)
	# A high sun behind the camera brings out the colours.
	result += (1.0 - low_sun) * 0.4 * smoothstep(0.8, 2.2, angle)
	return result


## Share of the way that is free for the camera.
static func _free(player: Player, from: Vector3, to: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, to, player.collision_mask, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return 1.0 if hit.is_empty() else clampf(from.distance_to(hit.position) / maxf(from.distance_to(to), 0.01) - 0.08, 0.0, 1.0)


## How far one sees over the land in a level direction before it rises to the
## height of the eyes, metres.
static func sight(shape: TerrainShape, from: Vector3, way: Vector3) -> float:
	var far: float = 6.0
	while far < WIDE:
		var x: float = from.x + way.x * far
		var z: float = from.z + way.z * far
		var ground: float = shape.height_at(x, z) if maxf(absf(x), absf(z)) < TerrainShape.HALF else shape.compute_height(x, z)
		if ground > from.y + far * 0.02 or shape.forest_at(x, z, ground) > 0.5 and ground + 12.0 > from.y:
			return far
		far *= 1.25
	return WIDE
