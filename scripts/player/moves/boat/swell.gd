class_name Swell
extends RefCounted
## Long waves that lift boats, made by the wind. The same sum of waves as in
## water.gdshader, so that a hull lies on the water one sees.

## [length in metres, direction x, z, share of the height, metres per second]
const WAVES: Array[Array] = [[17.0, 0.97, -0.24, 0.50, 5.1], [10.5, 0.80, -0.60, 0.32, 4.0], [7.0, 0.90, 0.43, 0.18, 3.3]]
const GROUP: StringName = &"boat_water"


## Metres from middle to crest.
static func strength() -> float:
	return 0.02 + 0.42 * smoothstep(3.0, 15.0, Weather.wind.length())


## The clock of the waves. It counts physics steps, and in a picture it stands where Smooth draws the hulls
## between two of them: so a boat never trembles against the water it lies on.
static func seconds() -> float:
	var steps: float = Engine.get_physics_frames()
	if not Engine.is_in_physics_frame():
		steps += Engine.get_physics_interpolation_fraction() - 1.0
	return fmod(steps / Engine.physics_ticks_per_second, 3600.0)


## depth: metres of water here; waves die out at the shore.
static func height_at(at: Vector3, depth: float) -> float:
	var t: float = seconds()
	var sum: float = 0.0
	for wave: Array in WAVES:
		sum += float(wave[3]) * sin(TAU / float(wave[0]) * (at.x * float(wave[1]) + at.z * float(wave[2]) - float(wave[4]) * t))
	return sum * strength() * smoothstep(0.2, 3.0, depth)


## Tells every lake here about the waves and about the hull that must stay dry. For _process().
static func show_on(tree: SceneTree, hull: Node3D, half: Vector2) -> void:
	for lake: Node in tree.get_nodes_in_group(GROUP):
		var paint: ShaderMaterial = (lake as GeometryInstance3D).material_override
		paint.set_shader_parameter(&"swell", strength())
		paint.set_shader_parameter(&"swell_seconds", seconds())
		if hull != null:
			var lies: Transform3D = Smooth.seen(hull)
			var yaw: float = lies.basis.get_euler().y
			paint.set_shader_parameter(&"dry_hull", Vector4(lies.origin.x, lies.origin.z, sin(yaw), cos(yaw)))
			paint.set_shader_parameter(&"dry_half", half)
