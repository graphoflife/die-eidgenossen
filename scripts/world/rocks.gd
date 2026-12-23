extends Node3D
## Draws the rocks of RockField and the small stones beside the paths. One
## MultiMesh per shape and cell; large rocks stop the player.

## Rocks above this half width are solid.
@export var solid_from: float = 0.45
## Small stones per metre of path or lane.
@export var stones_per_metre: float = 1.6
@export var cell_size: float = 150.0
@export var pebble_cell: float = 64.0
## Boulders, stones and pebbles vanish beyond these distances.
@export var boulder_reach: float = 330.0
@export var stone_reach: float = 95.0
@export var pebble_reach: float = 48.0
## Half widths from which a rock counts as a stone or a boulder.
@export var stone_from: float = 0.16
@export var boulder_from: float = 0.55

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()
## One body per piece of land: a single one with all rocks takes long to build.
var _bodies: Dictionary = {}
var _places: Dictionary = {}
var _customs: Dictionary = {}


func _ready() -> void:
	_rng.seed = 41
	_material.shader = preload("res://shaders/boulder.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"height_tex", _shape.height_texture)
	_material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	_material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	for rock: RockField.Rock in RockField.shared().rocks:
		var detail: int = 2 if rock.radius > boulder_from else (1 if rock.radius > stone_from else 0)
		_add(rock.kind, rock.number, detail, rock.place, Color(0.72 + 0.5 * fposmod(rock.luck * 7.0, 1.0), rock.moss, rock.luck, rock.lichen))
		if rock.radius > solid_from:
			_make_solid(rock)
	# In the tree only when complete, or every shape would be counted again.
	for body: StaticBody3D in _bodies.values():
		add_child(body)
	_line_paths()
	_build()


## The body has the true shape, so one can climb the flat ones. Stones in the
## water are balls with a node of their own: water.gd paints wakes behind them.
func _make_solid(rock: RockField.Rock) -> void:
	var at: Vector3 = rock.place.origin
	var key := Vector2i(floori(at.x / pebble_cell), floori(at.z / pebble_cell))
	if not _bodies.has(key):
		_bodies[key] = StaticBody3D.new()
	var body: StaticBody3D = _bodies[key]
	if _shape.is_wet(at.x, at.z, 0.5):
		var ball := SphereShape3D.new()
		ball.radius = rock.radius * 0.85
		var node := CollisionShape3D.new()
		node.shape = ball
		node.position = at
		body.add_child(node)
		return
	var form := ConvexPolygonShape3D.new()
	form.points = Transform3D(rock.place.basis, Vector3.ZERO) * RockShapes.hull(rock.kind, rock.number)
	var holder: int = body.create_shape_owner(body)
	body.shape_owner_set_transform(holder, Transform3D(Basis.IDENTITY, at))
	body.shape_owner_add_shape(holder, form)


## Stones that feet and wheels have pushed aside, and more in the banks.
func _line_paths() -> void:
	for way: GradedWay in _shape.ways:
		if way.kind == GradedWay.Kind.STREET:
			continue
		var line: PackedVector2Array = way.line
		for i: int in line.size() - 1:
			var along: Vector2 = line[i + 1] - line[i]
			var beside: Vector2 = Vector2(-along.y, along.x).normalized()
			for n: int in int(along.length() * stones_per_metre + _rng.randf()):
				var side: float = (1.0 if _rng.randf() < 0.5 else -1.0) * (way.tread + 0.25 + absf(_rng.randfn(0.0, 0.9)))
				var p: Vector2 = line[i] + along * _rng.randf() + beside * side
				# Not on the lane that branches off here.
				if _shape.building_distance(p.x, p.y) < 0.4 or _shape.is_wet(p.x, p.y, 0.1) or _shape.trodden_distance(p.x, p.y) < 0.2:
					continue
				var size: float = 0.035 + (0.15 if absf(side) < way.half else 0.24) * pow(_rng.randf(), 3.0)
				var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
				_add(_rng.randi() % 3, _rng.randi() % RockShapes.PER_KIND, 0, Transform3D(turn.scaled(Vector3.ONE * size), Vector3(p.x, _shape.height_at(p.x, p.y) - size * 0.16, p.y)),
						Color(_rng.randf_range(0.75, 1.2), _rng.randf_range(0.0, 0.35), _rng.randf(), _rng.randf_range(0.0, 0.5)))


func _add(kind: int, number: int, detail: int, place: Transform3D, custom: Color) -> void:
	# Pebbles need fewer shapes, which saves draw calls.
	if detail == 0:
		number = 0
		kind = RockShapes.Kind.ROUND if kind == RockShapes.Kind.ROUND else RockShapes.Kind.SPLINTER
	elif detail == 1:
		number = 0
	var cell: float = cell_size if detail > 0 else pebble_cell
	var key := Vector4i(floori(place.origin.x / cell), floori(place.origin.z / cell), kind * RockShapes.PER_KIND + number, detail)
	if not _places.has(key):
		_places[key] = [] as Array[Transform3D]
		_customs[key] = [] as Array[Color]
	(_places[key] as Array[Transform3D]).append(place)
	(_customs[key] as Array[Color]).append(custom)


func _build() -> void:
	for key: Vector4i in _places:
		var cell: float = cell_size if key.w > 0 else pebble_cell
		var origin := Vector3((key.x + 0.5) * cell, 0.0, (key.y + 0.5) * cell)
		origin.y = _shape.height_at(origin.x, origin.z)
		@warning_ignore("integer_division")
		var form: ArrayMesh = RockShapes.mesh((key.z / RockShapes.PER_KIND) as RockShapes.Kind, key.z % RockShapes.PER_KIND, key.w)
		var instance: MultiMeshInstance3D = Planting.make(form, _places[key], _customs[key], origin, _material)
		instance.visibility_range_end = [pebble_reach, stone_reach, boulder_reach][key.w] + cell * 0.7
		# Shadows of the small stones would cost 1 ms; the soil at their foot does it too.
		if key.w == 2:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(instance)
	_places.clear()
	_customs.clear()
