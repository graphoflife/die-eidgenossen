class_name ValleyWayside
extends Node3D
## Places to go to in the meadows: great boulders that ice or the walls once left there,
## with their splinters; low walls of stones that farmers cleared from the grass; hedges of
## hazel. What stands where: "meadows" in land.json. Plants keep away, see ValleyShape.is_free().

## Walls: stones per metre in the lower row, their half width, height of the wall in metres.
@export var stones_per_metre: float = 1.55
@export var stone_size := Vector2(0.30, 0.46)
@export var wall_high: float = 1.05
@export var wall_reach: float = 230.0
@export var splinter_reach: float = 170.0
## Hazel bushes: metres between them, size (1 = about 3.5 m high).
@export var hedge_gap: float = 1.9
@export var hedge_size := Vector2(0.5, 0.78)
## Splinters around each boulder, and how far they have rolled, in half widths of the boulder.
@export var splinters: int = 9
@export var rolled := Vector2(1.0, 2.2)
@export var brightness := Vector2(1.0, 1.45)
## Piles are of darker stone than the walls of the valley: against those they would not be seen.
@export var pile_shade: float = 0.42

const SEED: int = 11
## Walls are drawn in pieces of so many metres, so that only what is in sight is drawn.
const PIECE: float = 24.0
## Boulders on their flat side look like loaves: leaning a little they have come to rest.
const LEAN: float = 0.22

var _shape: ValleyShape
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _material := ShaderMaterial.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_rng.seed = SEED
	_material.shader = preload("res://shaders/boulder.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"height_tex", _shape.height_texture)
	_material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	_material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	for id: String in ValleyPlan.boulders():
		_lay_group(ValleyPlan.boulders()[id])
	for id: String in ValleyPlan.meadow_lines("walls"):
		_build_wall(ValleyPlan.meadow_line("walls", id))
	for id: String in ValleyPlan.meadow_lines("hedges"):
		_plant_hedge(ValleyPlan.meadow_line("hedges", id))
	add_child(_body)


## stones = rows of [x, z, half width], one after the other in the grass. A fourth value makes a pile:
## 0 = stands on the ground there, 1 = lies on top of the one before.
func _lay_group(stones: Array) -> void:
	var places: Dictionary[Vector2i, Array] = {}
	var top: float = 0.0
	for stone: Array in stones:
		var size: float = stone[2]
		var at := Vector2(stone[0], stone[1])
		var turn := Basis.from_euler(Vector3(_rng.randf_range(-LEAN, LEAN), _rng.randf() * TAU, _rng.randf_range(-LEAN, LEAN)))
		turn *= Basis.from_scale(Vector3(size * _rng.randf_range(0.9, 1.15), size * _rng.randf_range(0.95, 1.25), size * _rng.randf_range(0.9, 1.1)))
		var low: float = INF
		for side: int in 6:
			var foot: Vector2 = at + Vector2.from_angle(side * TAU / 6.0) * size * 0.8
			low = minf(low, _shape.height_at(foot.x, foot.y))
		var place := Transform3D(turn, Vector3(at.x, low + size * 0.45, at.y))
		var number: int = _rng.randi() % RockShapes.PER_KIND
		if stone.size() > 3:
			var highest: float = 0.0
			for corner: Vector3 in RockShapes.hull(RockShapes.Kind.BLOCK, number):
				highest = maxf(highest, (turn * corner).y)
			place.origin.y = _shape.height_at(at.x, at.y) + highest * 0.4 if stone[3] == 0 else top + highest * 0.72
			top = place.origin.y + highest * 0.94
		_put(places, Vector2i(number, 2 if size > 1.2 else 1), place)
		if size < 1.5:
			continue
		for i: int in splinters:
			var off: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * size * _rng.randf_range(rolled.x, rolled.y)
			var small: float = size * _rng.randf_range(0.06, 0.2)
			if _shape.trodden_distance(at.x + off.x, at.y + off.y) < small + 0.5:
				continue
			var rest := Basis.from_euler(Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3.ONE * small)
			_put(places, Vector2i(_rng.randi() % RockShapes.PER_KIND, 0), Transform3D(rest, _shape.on_ground(at + off, small * 0.3)))
	_show(places, Vector2(stones[0][0], stones[0][1]), splinter_reach, pile_shade if stones[0].size() > 3 else 1.0)


## Two rows of field stones, the upper ones in the gaps of the lower ones.
func _build_wall(line: PackedVector2Array) -> void:
	var course := KitLine.new(line, 1.0 / stones_per_metre)
	var places: Dictionary[Vector2i, Array] = {}
	var began: Vector2 = course.points[0]
	for i: int in course.points.size() - 1:
		var at: Vector2 = course.points[i]
		var way: Vector2 = (course.points[i + 1] - at).normalized()
		if at.distance_to(began) > PIECE:
			_show(places, began, wall_reach)
			places = {}
			began = at
		for row: int in 3:
			# The lower row is two stones wide, the upper one lies on both.
			var size: float = _rng.randf_range(stone_size.x, stone_size.y)
			var aside: float = [0.25, -0.25, 0.0][row]
			var spot: Vector2 = at + way.orthogonal() * (aside + _rng.randf_range(-0.05, 0.05)) + way * (0.26 if row == 2 else 0.0)
			var turn := Basis(Vector3.UP, atan2(-way.y, way.x) + _rng.randf_range(-0.35, 0.35)) * Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2)))
			turn *= Basis.from_scale(Vector3(size * 1.25, size, size))
			_put(places, Vector2i(_rng.randi() % RockShapes.PER_KIND, 0), Transform3D(turn, _shape.on_ground(spot, wall_high * (0.72 if row == 2 else 0.24))), false)
	_show(places, began, wall_reach)
	# Bumped into as a whole: single stones would hold on to the feet.
	for i: int in line.size() - 1:
		var steps: int = maxi(ceili(line[i].distance_to(line[i + 1]) / 3.0), 1)
		for k: int in steps:
			var a: Vector3 = _shape.on_ground(line[i].lerp(line[i + 1], float(k) / steps))
			var b: Vector3 = _shape.on_ground(line[i].lerp(line[i + 1], float(k + 1) / steps))
			var form := BoxShape3D.new()
			form.size = Vector3(a.distance_to(b) + 0.3, wall_high + 0.4, 0.75)
			_solid(form, Transform3D(Basis.looking_at(b - a) * Basis(Vector3.UP, PI * 0.5), (a + b) * 0.5 + Vector3.UP * (wall_high * 0.5 - 0.2)))


func _plant_hedge(line: PackedVector2Array) -> void:
	var course := KitLine.new(line, hedge_gap)
	var run := PackedVector3Array()
	for i: int in course.points.size():
		run.append(_shape.on_ground(course.points[i] + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4))))
	# Two sizes side by side, or it would look cut.
	for part: int in 2:
		var spots := PackedVector3Array()
		for i: int in run.size():
			if (i * 7 + floori(i / 3.0)) % 2 == part:
				spots.append(run[i])
		TreeKinds.plant(self, "hazel", spots, hedge_size.x if part == 0 else hedge_size.y)


## key = (number of the shape, detail)
func _put(places: Dictionary[Vector2i, Array], key: Vector2i, place: Transform3D, is_solid: bool = true) -> void:
	(places.get_or_add(key, [] as Array[Transform3D]) as Array[Transform3D]).append(place)
	if not is_solid or place.basis.y.length() < 0.35:
		return
	var form := ConvexPolygonShape3D.new()
	form.points = Transform3D(place.basis, Vector3.ZERO) * RockShapes.hull(RockShapes.Kind.BLOCK, key.x)
	_solid(form, Transform3D(Basis.IDENTITY, place.origin))


func _solid(form: Shape3D, place: Transform3D) -> void:
	var holder: int = _body.create_shape_owner(_body)
	_body.shape_owner_set_transform(holder, place)
	_body.shape_owner_add_shape(holder, form)


func _show(places: Dictionary[Vector2i, Array], at: Vector2, reach: float, shade: float = 1.0) -> void:
	for key: Vector2i in places:
		var customs: Array[Color] = []
		for i: int in places[key].size():
			customs.append(Color(_rng.randf_range(brightness.x, brightness.y) * shade, _rng.randf_range(0.1, 0.6), _rng.randf(), _rng.randf_range(0.2, 0.7)))
		var drawn: MultiMeshInstance3D = Planting.make(RockShapes.mesh(RockShapes.Kind.BLOCK, key.x, key.y), places[key], customs, _shape.on_ground(at), _material)
		if key.y == 0:
			drawn.visibility_range_end = reach
		add_child(drawn)
