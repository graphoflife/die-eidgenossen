class_name ValleyNiche
extends Node3D
## Beside the closed passage a piece of standing rock with a niche at the height of the eyes. In it
## five round drill holes: they lead from the valley outwards. Who looks at them understands who
## brought the mountain down. The node knows no story; "niche" in land.json is where one stands.

## Half width and height of the rock, metres.
@export var half_wide: float = 2.1
@export var high: float = 3.3
## Middle of the niche above the ground, its half width, half height and depth.
@export var eyes: float = 1.55
@export var niche := Vector3(0.98, 0.56, 0.85)
@export var hole_radius: float = 0.034
## From the middle of the niche, aside and up.
@export var holes: Array[Vector2] = [Vector2(-0.52, 0.03), Vector2(-0.25, -0.10), Vector2(0.02, 0.07), Vector2(0.29, -0.07), Vector2(0.55, 0.08)]
@export var brightness: float = 1.35

const GRID: float = 0.11
## Soot and crushed stone reach so many radii around a hole.
const STAIN: float = 4.5

var _noise := FastNoiseLite.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var shape := TerrainShape.shared() as ValleyShape
	_noise.frequency = 0.55
	_noise.seed = 21
	var stand: Vector2 = ValleyPlan.point("niche")
	var ground: float = shape.height_at(stand.x, stand.y)
	var rock := Node3D.new()
	# The rock faces +z; its front stands 1.3 m before whoever looks at it.
	var back: Vector2 = ValleyPlan.point("rock_face").direction_to(ValleyPlan.point("rock_through"))
	rock.transform = Transform3D(Basis.looking_at(Vector3(back.x, 0.0, back.y)), Vector3(stand.x, ground, stand.y) + Vector3(back.x, 0.0, back.y) * 1.3)
	add_child(rock)
	_build_rock(rock, shape)
	for i: int in holes.size():
		_drill(rock, i)


## How far the surface stands before (+) or behind (-) the front of the rock.
func _surface(aside: float, up: float) -> float:
	var out: float = _noise.get_noise_2d(aside * 2.0, up * 2.0) * 0.26 + _noise.get_noise_2d(aside * 6.0 + 50.0, up * 6.0) * 0.07
	var from_heart := Vector2(aside / niche.x, (up - eyes) / niche.y).length()
	var inside: float = smoothstep(1.10, 0.86, from_heart + _noise.get_noise_2d(aside * 5.0, up * 5.0 + 90.0) * 0.18)
	# The back of the niche is even: here somebody worked.
	out = lerpf(out, -niche.z + out * 0.12, inside)
	# Broken off aslant, narrower at its head.
	var leans: float = aside / half_wide
	var edge: float = maxf(absf(leans) * (0.86 + 0.24 * up / high), up / (high * (0.90 + 0.20 * leans))) + _noise.get_noise_2d(aside * 1.8 - 30.0, up * 1.8) * 0.34
	# Beds of the rock: some stand out, some lie back.
	out += 0.12 * floorf(fposmod(up * 1.7 + aside * 0.25 + 0.3, 2.0)) * (1.0 - inside)
	return out - 2.2 * smoothstep(0.84, 1.08, edge)


func _build_rock(rock: Node3D, shape: ValleyShape) -> void:
	var across: int = ceili(half_wide * 2.0 * 1.12 / GRID)
	var tall: int = ceili((high * 1.12 + 0.5) / GRID)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := PackedVector3Array()
	for y: int in tall + 1:
		for x: int in across + 1:
			var aside: float = (x - across * 0.5) * GRID
			var up: float = y * GRID - 0.5
			points.append(Vector3(aside, up, _surface(aside, up)))
			tool.add_vertex(points[-1])
	var faces := PackedVector3Array()
	for y: int in tall:
		for x: int in across:
			var a: int = y * (across + 1) + x
			for i: int in [a, a + across + 1, a + 1, a + 1, a + across + 1, a + across + 2]:
				tool.add_index(i)
				faces.append(points[i])
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/boulder.gdshader")
	paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	paint.set_shader_parameter(&"pattern_tex", Patterns.stack())
	paint.set_shader_parameter(&"height_tex", shape.height_texture)
	paint.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	paint.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	paint.set_shader_parameter(&"tumbled", 1.0)
	rock.add_child(Planting.make(tool.commit(), [Transform3D.IDENTITY] as Array[Transform3D], [Color(brightness, 0.05, 0.4, 0.1)] as Array[Color], Vector3.ZERO, paint))
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(faces)
	var holder := CollisionShape3D.new()
	holder.shape = form
	var body := StaticBody3D.new()
	body.add_child(holder)
	rock.add_child(body)


func _drill(rock: Node3D, number: int) -> void:
	var at: Vector2 = holes[number]
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * hole_radius * STAIN * 2.0
	var hole := MeshInstance3D.new()
	hole.mesh = sheet
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/drill_hole.gdshader")
	paint.set_shader_parameter(&"stain", STAIN)
	paint.set_shader_parameter(&"seed", float(number))
	hole.material_override = paint
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.visibility_range_end = 40.0
	var up: float = eyes + at.y
	# On the rock around it, just clear of its highest spot.
	var front: float = -INF
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		front = maxf(front, _surface(at.x + corner.x * hole_radius * 2.0, up + corner.y * hole_radius * 2.0))
	hole.position = Vector3(at.x, up, front + 0.012)
	rock.add_child(hole)
