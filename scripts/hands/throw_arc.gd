class_name ThrowArc
extends MultiMeshInstance3D
## Dots along the way a thrown thing will take, and a ring where it meets something.

const DOTS: int = 48
## Seconds between two dots.
const STEP: float = 0.045
## So many dots, then a look for things that are no bodies: straw men, jugs, hens.
const LOOK: int = 4
const DOT: float = 0.055
const COLOR := Color(0.96, 0.33, 0.05, 1.0)
## The ring: radius for each metre of distance, and its least one.
const RING := Vector2(0.024, 0.20)

## Where it comes down, in the world.
var end := Vector3.ZERO

var _ray := PhysicsRayQueryParameters3D.new()
var _ring := MeshInstance3D.new()


func _ready() -> void:
	top_level = true
	var dot := SphereMesh.new()
	dot.radius = DOT
	dot.height = DOT * 2.0
	dot.radial_segments = 10
	dot.rings = 5
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = COLOR
	paint.disable_receive_shadows = true
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = dot
	multimesh.instance_count = DOTS
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.80
	ring.outer_radius = 1.0
	ring.rings = 36
	ring.ring_segments = 8
	_ring.mesh = ring
	_ring.material_override = paint
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	hide()


## So that the thing comes down exactly at the middle of the picture.
static func velocity_for(thing: Carried, player: Player, reach: float) -> Vector3:
	var camera: Camera3D = player.get_node(^"CameraRig/Arm/Camera")
	var goal: Vector3 = camera.global_position - camera.global_basis.z * reach
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, goal, player.collision_mask, [player.get_rid()])
	var seen: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if not seen.is_empty():
		goal = seen.position
	# People and animals have no bodies, but they are meant.
	var somebody: Hit = HitFinder.on_the_way(thing, camera.global_position, goal, 0.12, thing)
	if somebody != null:
		goal = somebody.at
	var way_there: Vector3 = goal - thing.global_position - Vector3.UP * Carried.MIDDLE
	var seconds: float = maxf(way_there.length() / thing.throw_speed(), 0.12)
	# It falls in steps, a little more than a smooth curve.
	return way_there / seconds + Vector3.UP * 0.5 * Carried.GRAVITY * (seconds + player.get_physics_process_delta_time())


## In the same steps as Carried._drop(), and as wide as the thing: what the arc
## promises must come true, also close to an edge.
func lay(thing: Carried, velocity: Vector3, thrower: CollisionObject3D) -> void:
	global_transform = Transform3D.IDENTITY
	_ray.exclude = [thrower.get_rid()]
	_ring.visible = false
	var step: float = get_physics_process_delta_time()
	var between: int = maxi(roundi(STEP / step), 1)
	var from: Vector3 = thing.global_position + Vector3.UP * Carried.MIDDLE
	var at: Vector3 = from
	end = from
	var count: int = 0
	var looked: Vector3 = from
	for i: int in DOTS * between:
		var ahead: Vector3 = velocity.normalized() * Vector3(1, 0, 1) * thing.footprint() * 0.8
		_ray.from = at
		_ray.to = at + velocity * step + ahead
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			end = hit.position
		if not hit.is_empty() or (i + 1) % (between * LOOK) == 0:
			var somebody: Hit = HitFinder.on_the_way(thing, looked, at if hit.is_empty() else end, thing.footprint() * 0.6, thing)
			looked = at
			if somebody != null and HitFinder.thing(somebody) != thrower:
				end = somebody.at
				hit = {"normal": -velocity.normalized()}
		if not hit.is_empty():
			_lay_ring(hit.normal, from.distance_to(end))
			while count > 0 and multimesh.get_instance_transform(count - 1).origin.distance_to(from) > end.distance_to(from):
				count -= 1
			break
		velocity.y -= Carried.GRAVITY * step
		at += velocity * step
		end = at
		if (i + 1) % between == 0:
			multimesh.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.6, 1.1, float(count) / DOTS)), at))
			count += 1
	multimesh.visible_instance_count = count
	show()


## Flat on what it meets, and breathing a little, so that the eye finds it.
func _lay_ring(out: Vector3, far: float) -> void:
	var wide: float = maxf(RING.x * far, RING.y) * (1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.009))
	var turn := Basis(Quaternion(Vector3.UP, out)) if out.y > -0.999 else Basis.IDENTITY
	_ring.global_transform = Transform3D(turn.scaled_local(Vector3(wide, wide * 0.6, wide)), end + out * 0.02)
	_ring.visible = true
