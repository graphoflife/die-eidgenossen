class_name WorkRock
extends Node3D
## A rock that can be worked with pickaxe and hammer. Its shape is a swollen
## block; every point of its skin belongs to a direction, so cracks, wedges and
## bands of quartz lie exactly on it. The front looks towards local +z.
## split_rock.gd and crystal_cleft.gd build on it.

## A place where a blow can land.
class Spot:
	var at: Vector3
	var out: Vector3
	## 0 = untouched, 1 = open.
	var depth: float = 0.0
	## 0 = dead rock, 1 = here it gives way.
	var worth: float = 0.0
	## Seconds the player has looked at it closely.
	var known: float = 0.0
	var open: bool = true

const GROUP: StringName = &"work_rocks"

var half := Vector3(1.5, 1.05, 0.95)
var spots: Array[Spot] = []
## Material of the outer skin, see wear().
var look: ShaderMaterial

var _noise := FastNoiseLite.new()
static var _skin: ShaderMaterial
var _work: LandTraces.Work


func _init(size: Vector3, luck: int) -> void:
	half = size
	_noise.seed = luck
	_noise.frequency = 0.9
	_noise.fractal_octaves = 3
	add_to_group(GROUP)


# --- What the skill asks -----------------------------------------------------------

## &"pick" or &"hammer".
func tool() -> StringName:
	return &"pick"


## A blow of the pickaxe or hammer. &"good", &"bad" or &"light".
func strike(_spot: Spot, _force: float, _good: bool) -> StringName:
	return &"bad"


## Knocking on the rock: 0 = full and hard, 1 = hollow.
func knock(_spot: Spot) -> float:
	return 0.0


## What hands could do now, "" = nothing.
func offer() -> String:
	return ""


func use_hands() -> void:
	pass


# --- Coming back to it ----------------------------------------------------------------

## Each kind of rock calls this when it stands: work of an earlier visit is still there.
func recall_work() -> void:
	_work = LandTraces.here()
	var data: Dictionary = _work.rocks.get(LandTraces.spot(global_position), {})
	if not data.is_empty():
		_recall(data)


func _exit_tree() -> void:
	if _work != null:
		_work.rocks[LandTraces.spot(global_position)] = _to_memory()


func _to_memory() -> Dictionary:
	return {}


func _recall(_data: Dictionary) -> void:
	pass


# --- Shape --------------------------------------------------------------------------

## The point of the skin in a direction.
func skin(way: Vector3) -> Vector3:
	way = way.normalized()
	var p: float = 3.4
	var swell: float = pow(pow(absf(way.x), p) + pow(absf(way.y), p) + pow(absf(way.z), p), -1.0 / p)
	return way * swell * half * (1.0 + 0.17 * _noise.get_noise_3dv(way * 1.6))


func skin_normal(way: Vector3) -> Vector3:
	way = way.normalized()
	var side: Vector3 = way.cross(Vector3(0.31, 0.83, 0.47)).normalized()
	var up: Vector3 = side.cross(way)
	var n: Vector3 = (skin(way + side * 0.06) - skin(way - side * 0.06)).cross(skin(way + up * 0.06) - skin(way - up * 0.06)).normalized()
	return n if n.dot(way) > 0.0 else -n


func spot_at(way: Vector3, worth: float) -> Spot:
	var spot := Spot.new()
	spot.at = skin(way)
	spot.out = skin_normal(way)
	spot.worth = worth
	spots.append(spot)
	return spot


## One half of the rock; side = 1 is the half towards +x. The poles lie at both
## ends, so the edge runs exactly along the middle crack. inner = the face in it.
func half_mesh(side: float, inner: bool) -> ArrayMesh:
	var around: int = 26
	var rows: int = 5 if inner else 9
	var points: Array[PackedVector3Array] = []
	for row: int in rows + 1:
		var ring := PackedVector3Array()
		for i: int in around + 1:
			var turn: float = TAU * (i % around) / around
			var flat := Vector3(0, sin(turn), cos(turn))
			if inner:
				# From the edge to the middle, rough as freshly broken rock.
				var share: float = 1.0 - float(row) / rows
				var edge: Vector3 = skin(Vector3(_wander(turn), flat.y, flat.z)) * share
				edge.x = _wander(turn) * share + 0.10 * _noise.get_noise_2d(edge.y * 2.2, edge.z * 2.2) * (1.0 - pow(share, 6.0))
				ring.append(edge)
			else:
				var polar: float = PI * 0.5 * row / rows
				ring.append(skin(Vector3(side * cos(polar) + _wander(turn) * sin(polar), flat.y * sin(polar), flat.z * sin(polar))))
		points.append(ring)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.set_smooth_group(0 if not inner else -1)
	var out: float = -side if inner else 0.0
	for row: int in rows:
		for i: int in around:
			_face(lines, points[row][i], points[row][i + 1], points[row + 1][i], out)
			_face(lines, points[row][i + 1], points[row + 1][i + 1], points[row + 1][i], out)
	lines.generate_normals()
	return lines.commit()


## The middle crack is not a ruler line.
func _wander(turn: float) -> float:
	return 0.09 * _noise.get_noise_2d(cos(turn) * 3.0, sin(turn) * 3.0 + 7.0)


func _face(lines: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: float) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length() < 0.000001:
		return
	var wrong: bool = n.x * out < 0.0 if out != 0.0 else n.dot(a + b + c) < 0.0
	for p: Vector3 in ([a, c, b] if wrong else [a, b, c]):
		lines.add_vertex(p)


## A mesh with the look of the rocks of the land; fresh = just broken.
static func draw(mesh: Mesh, fresh: bool, luck: float = 0.4) -> MultiMeshInstance3D:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_custom_data = true
	one.mesh = mesh
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	one.set_instance_custom_data(0, Color(1.75, 0.0, luck, 0.0) if fresh else Color(1.0, 0.20, luck, 0.7))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = one
	instance.material_override = _material()
	return instance


static func _material() -> ShaderMaterial:
	if _skin == null:
		_skin = _new_material(preload("res://shaders/boulder.gdshader"))
	return _skin


static func _new_material(shader: Shader) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.shader = shader
	it.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	it.set_shader_parameter(&"pattern_tex", Patterns.stack())
	it.set_shader_parameter(&"height_tex", TerrainShape.shared().height_texture)
	it.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	return it


## The land may have been changed: draw new next time.
static func forget() -> void:
	_skin = null


## The points of the skin in a row of directions, for cracks and veins.
func along(ways: Array[Vector3]) -> PackedVector3Array:
	var line := PackedVector3Array()
	for way: Vector3 in ways:
		line.append(skin(way))
	return line


## The outer skin of this rock with its own cracks and veins.
func wear(marks: RockMarks) -> void:
	look = _new_material(preload("res://shaders/work_rock.gdshader"))
	look.set_shader_parameter(&"marks_tex", marks.texture())
	look.set_shader_parameter(&"marks_reach", RockMarks.REACH)


func draw_skin(mesh: Mesh, luck: float = 0.4) -> MultiMeshInstance3D:
	var instance: MultiMeshInstance3D = WorkRock.draw(mesh, false, luck)
	instance.material_override = look
	return instance


static func solid(mesh: Mesh) -> StaticBody3D:
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = mesh.create_convex_shape(true, true)
	body.add_child(form)
	return body


func player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


## A falling or rolling stone meets the player.
func bump(at: Vector3, reach: float, push: Vector3, cost: float) -> bool:
	var who: Player = player()
	if who == null or Vector2(who.global_position.x - at.x, who.global_position.z - at.z).length() > reach:
		return false
	who.stagger(0.6, push)
	(who.get_node("Survival") as Survival).spend(cost)
	return true
