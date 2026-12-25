class_name FlightClouds
extends MultiMeshInstance3D
## A handful of small clouds that drift between the camera and the land during a
## journey, each with its shadow on the ground. They keep off the line, its head
## and the names: where one would come too near, it melts away.

const MOST: int = 11
const TRIES: int = 260
## Height of their middle above the lake level of Lucerne, metres.
const HIGH: float = 3400.0
## Half the side of a cloud, three sizes, as a share of the way from the eye to the land.
const SIZES: Array[float] = [0.034, 0.052, 0.080]
## The shadow lies at least so many half sides away, so that one sees how high the cloud is.
const SHADOW_APART: float = 1.1
## Metres per second. Hours pass up here, so they are quicker than on the ground.
const DRIFT := Vector2(95.0, 38.0)
const MELT: float = 0.7          ## share per second
const KEEP_OFF: float = 26.0     ## pixels between a cloud and what must be seen, at 1080 lines

## x, z, half the side, how much of it shows
var _clouds: Array[Vector4] = []
var _seeds: Array[Vector2] = []
var _material := ShaderMaterial.new()


func _init() -> void:
	_material.shader = preload("res://shaders/flight_puff.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.render_priority = 15
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	multimesh.mesh = quad
	multimesh.instance_count = MOST


## Around a point of the land, for an eye so many metres away.
func scatter(middle: Vector3, far: float, line: PackedVector3Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(middle.x) + int(middle.z) * 31
	for i: int in TRIES:
		if _clouds.size() >= MOST:
			break
		var half: float = far * SIZES[rng.randi() % SIZES.size()] * rng.randf_range(0.85, 1.15)
		var spot := Vector2(middle.x, middle.z) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * far * 0.78
		var free: bool = true
		for k: int in range(0, line.size(), 6):
			free = free and spot.distance_to(Vector2(line[k].x, line[k].z)) > half * 1.6 + far * 0.05
		for other: Vector4 in _clouds:
			free = free and spot.distance_to(Vector2(other.x, other.y)) > (half + other.z) * 1.5
		if free:
			_clouds.append(Vector4(spot.x, spot.y, half, 0.0))
			_seeds.append(Vector2(rng.randf(), rng.randf()))


func paint(light: Vector3, shadow: Vector3) -> void:
	_material.set_shader_parameter(&"bright", light)
	_material.set_shader_parameter(&"shade", light.lerp(shadow, 0.6))


## taken = what must be seen, on the screen. Returns the shadows for FarLand:
## x, z, half the side, strength, in the world.
func drift(delta: float, camera: Camera3D, strength: float, taken: Array[Rect2]) -> PackedVector4Array:
	var shadows := PackedVector4Array()
	visible = strength > 0.01
	_material.set_shader_parameter(&"strength", strength)
	if not visible:
		return shadows
	var view: float = get_viewport().get_visible_rect().size.y
	var margin: float = KEEP_OFF * view / 1080.0
	var sun: Vector3 = SunPath.sun(DayClock.hours)
	var aside: Vector2 = -Vector2(sun.x, sun.z) / maxf(sun.y, 0.30) * (HIGH - 300.0)
	for i: int in _clouds.size():
		var cloud: Vector4 = _clouds[i]
		cloud.x += DRIFT.x * delta
		cloud.y += DRIFT.y * delta
		var there: Vector3 = global_position + Vector3(cloud.x, HIGH, cloud.y)
		var clear: bool = not camera.is_position_behind(there)
		if clear:
			var spot: Vector2 = camera.unproject_position(there)
			var half: float = cloud.z / maxf(camera.global_position.distance_to(there), 1.0) / tan(deg_to_rad(camera.fov * 0.5)) * view * 0.5
			var box: Rect2 = Rect2(spot, Vector2.ZERO).grow_individual(half, half * 0.72, half, half * 0.72).grow(margin)
			for other: Rect2 in taken:
				clear = clear and not box.intersects(other)
		cloud.w = move_toward(cloud.w, 1.0 if clear else 0.0, MELT * delta)
		_clouds[i] = cloud
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cloud.x, HIGH, cloud.y)))
		multimesh.set_instance_custom_data(i, Color(_seeds[i].x, _seeds[i].y, smoothstep(0.0, 1.0, cloud.w), cloud.z))
		var apart: Vector2 = aside.normalized() * maxf(aside.length(), cloud.z * SHADOW_APART)
		shadows.append(Vector4(there.x + apart.x, there.z + apart.y, cloud.z, cloud.w * strength))
	for i: int in range(_clouds.size(), MOST):
		multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	return shadows
