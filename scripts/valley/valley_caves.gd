class_name ValleyCaves
extends Node3D
## Closes every CoveredWay: above it lies a lid, the old ground with its own look; the passage
## itself is lined with rock. Both are solid. Inside, the light of the sky is taken away.

## How far daylight finds its way in from the beginning and from the end of a passage, metres.
@export var day_reaches := Vector2(3.2, 10.0)
## The pocket of air in the outlet: metres along it, strength, reach.
@export var shimmer := Vector3(26.5, 0.30, 3.2)
@export var bars_light_energy: float = 8.0
@export var gloom := Color(0.30, 0.42, 0.50)
@export var gloom_energy: float = 0.10
@export var rock_brightness: float = 0.08
@export_group("Lining")
@export var arch: float = 0.3
@export var ring_step: float = 0.8
@export var ring_points: int = 22
## 1 = round, less = more like a room.
@export var roundness: float = 0.62
@export var rough: float = 0.38
## The lip around an opening: metres outwards, and back into the rock.
@export var lip := Vector2(3.2, 1.8)
@export_group("")

## The lid reaches so many metres over the ground beside it: further away that is drawn with coarse nets.
@export var overlap: int = 4
@export var lifted: float = 0.03

var _shape: ValleyShape
var _ragged := FastNoiseLite.new()


func _ready() -> void:
	Ahead.finish(self)
	_wear_ground(get_node(^"../Terrain").call(&"ground_material"))


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_ragged.frequency = 0.31
	var body := StaticBody3D.new()
	for way: CoveredWay in _shape.covered:
		if way.dug.is_empty():
			continue
		_cover(way, body)
		_line(way, body)
	add_child(body)


func _cover(way: CoveredWay, body: StaticBody3D) -> void:
	var cells: Dictionary[Vector2i, bool] = {}
	for spot: Vector2i in way.dug:
		for dz: int in range(-1 - overlap, 1 + overlap):
			for dx: int in range(-1 - overlap, 1 + overlap):
				cells[spot + Vector2i(dx, dz)] = true
	var heights: PackedFloat32Array = _shape.heights.duplicate()
	var tops: Dictionary[Vector2i, float] = {}
	## Corners of the trench where the rock ends and the passage lies open.
	var is_open: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		for corner: Vector2i in _corners(cell):
			if tops.has(corner):
				continue
			tops[corner] = way.dug.get(corner, _shape.height_at(corner.x, corner.y))
			if way.dug.has(corner):
				# An arch: the opening is lower at its sides.
				var here: Vector4 = way.at(Vector2(corner))
				var ceiling: float = ValleyShape.LEVEL + here.z - arch * here.w * pow(here.x / here.w, 2.0) + _ragged.get_noise_2d(corner.x, corner.y) * 1.3
				# In front of the rock the trench is shallow and stays open to its edges.
				if tops[corner] < maxf(ceiling, ValleyShape.LEVEL + here.y + 1.9):
					is_open[corner] = true
					tops[corner] = maxf(ceiling, tops[corner])
			heights[(corner.y + int(TerrainShape.HALF)) * TerrainShape.RES + corner.x + int(TerrainShape.HALF)] = tops[corner] + lifted
	# In front of the edge the picture of the heights falls off steeply, or the edge would be drawn as a lawn.
	for corner: Vector2i in is_open:
		var is_edge: bool = false
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				is_edge = is_edge or tops.has(corner + Vector2i(dx, dz)) and way.dug.has(corner + Vector2i(dx, dz)) and not is_open.has(corner + Vector2i(dx, dz))
		if not is_edge:
			heights[(corner.y + int(TerrainShape.HALF)) * TerrainShape.RES + corner.x + int(TerrainShape.HALF)] = tops[corner] - 9.0
	# Only over rock and close beside it, not along the open trench.
	var holds: Dictionary[Vector2i, bool] = {}
	for spot: Vector2i in way.dug:
		if not is_open.has(spot):
			for dz: int in range(-1 - overlap, 1 + overlap):
				for dx: int in range(-1 - overlap, 1 + overlap):
					holds[spot + Vector2i(dx, dz)] = true
	var numbers: Dictionary[Vector2i, int] = {}
	var above := SurfaceTool.new()
	above.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var middle: Vector3 = _shape.on_ground(way.box.get_center())
	for cell: Vector2i in holds:
		var corners: Array[Vector2i] = _corners(cell)
		var is_dug: bool = corners.any(func(corner: Vector2i) -> bool: return way.dug.has(corner))
		if corners.all(func(corner: Vector2i) -> bool: return is_open.has(corner)) or is_dug and not corners.any(func(corner: Vector2i) -> bool: return way.dug.has(corner) and not is_open.has(corner)):
			continue
		# Beside the open trench before the rockfall the road goes on by itself; there the lid showed as a pale slab.
		if way.id == "rock_passage" and not is_dug and _is_beside(cell, is_open):
			continue
		for corner: Vector2i in corners:
			if not numbers.has(corner):
				numbers[corner] = numbers.size()
				above.set_normal(Vector3.UP)
				# No sliding between coarse nets, see terrain.gdshader.
				above.set_uv(Vector2(1.0, 0.0))
				above.add_vertex(Vector3(corner.x - middle.x, 0.0, corner.y - middle.z))
		for k: int in [0, 1, 2, 1, 3, 2]:
			above.add_index(numbers[corners[k]])
			if is_dug:
				faces.append(Vector3(corners[k].x, tops[corners[k]], corners[k].y))
	var lid := MeshInstance3D.new()
	lid.name = "Lid_" + way.id
	lid.mesh = above.commit()
	lid.position = middle
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	# The shader lifts it, the engine cannot know how high.
	lid.custom_aabb = AABB(Vector3(-way.box.size.x, -60.0, -way.box.size.y), Vector3(way.box.size.x * 2.0, 260.0, way.box.size.y * 2.0))
	lid.set_meta(&"heights", ImageTexture.create_from_image(Image.create_from_data(TerrainShape.RES, TerrainShape.RES, false, Image.FORMAT_RF, heights.to_byte_array())))
	add_child(lid)
	_add_solid(faces, body)


func _is_beside(cell: Vector2i, open: Dictionary[Vector2i, bool]) -> bool:
	for dz: int in range(-overlap - 1, overlap + 3):
		for dx: int in range(-overlap - 1, overlap + 3):
			if open.has(cell + Vector2i(dx, dz)):
				return true
	return false


func _corners(cell: Vector2i) -> Array[Vector2i]:
	return [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]


func _add_solid(faces: PackedVector3Array, body: StaticBody3D) -> void:
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = form
	body.add_child(collision)


## Rings of rock along the passage, from where it goes under the rock to where it comes out.
func _line(way: CoveredWay, body: StaticBody3D) -> void:
	var from: float = 0.0
	var to: float = way.length()
	while from < to and not _is_under(way, from):
		from += 0.25
	var is_closed: bool = _is_under(way, to)
	while to > from and not _is_under(way, to):
		to -= 0.25
	_darken(way, from, to, is_closed)
	_break_edge(way, from)
	if way.id == "outlet":
		_shine_in(way, to)
	elif not is_closed:
		_break_edge(way, to, -1.0)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.24
	noise.seed = way.id.hash()
	var rings: Array[PackedVector3Array] = [_ring(way, from, from + lip.y, lip.x, noise)]
	var count: int = maxi(ceili((to - from) / ring_step), 2)
	for i: int in count + 1:
		var metres: float = lerpf(from, to, float(i) / count)
		rings.append(_ring(way, metres, metres, 0.0, noise))
	if is_closed:
		var end: PackedVector3Array = rings[-1].duplicate()
		var heart := Vector3.ZERO
		for point: Vector3 in end:
			heart += point / end.size()
		for i: int in end.size():
			end[i] = heart + (end[i] - heart) * 0.02
		rings.append(end)
	else:
		rings.append(_ring(way, to, to - lip.y, lip.x, noise))
	var middle: Vector3 = _shape.on_ground(way.box.get_center())
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: PackedVector3Array in rings:
		for point: Vector3 in ring:
			tool.add_vertex(point - middle)
	var faces := PackedVector3Array()
	for r: int in rings.size() - 1:
		for i: int in ring_points:
			var next: int = (i + 1) % ring_points
			for corner: Vector2i in [Vector2i(r, i), Vector2i(r + 1, i), Vector2i(r, next), Vector2i(r, next), Vector2i(r + 1, i), Vector2i(r + 1, next)]:
				tool.add_index(corner.x * ring_points + corner.y)
				faces.append(rings[corner.x][corner.y])
	tool.generate_normals()
	var rock: MultiMeshInstance3D = Planting.make(tool.commit(), [Transform3D(Basis.IDENTITY, middle)] as Array[Transform3D], [Color(rock_brightness, 0.0, 0.0, 0.0)] as Array[Color], middle, _rock_material())
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(rock)
	_add_solid(faces, body)


func _is_under(way: CoveredWay, metres: float) -> bool:
	var here: Array = way.along(metres)
	return _shape.ground_before(here[0]) > ValleyShape.LEVEL + float(here[2]) + 0.4


## One cross-section. wider = metres larger all around, stands_at = where along the passage it stands.
func _ring(way: CoveredWay, metres: float, stands_at: float, wider: float, noise: FastNoiseLite) -> PackedVector3Array:
	var here: Array = way.along(metres)
	var middle: Vector2 = way.along(stands_at)[0]
	var ahead: Vector2 = ((way.along(metres + 0.6)[0] as Vector2) - (way.along(maxf(metres - 0.6, 0.0))[0] as Vector2)).normalized()
	var aside := Vector2(-ahead.y, ahead.x)
	var low: float = ValleyShape.LEVEL + float(here[1]) - wider
	var high: float = ValleyShape.LEVEL + float(here[2]) + wider
	var points := PackedVector3Array()
	for i: int in ring_points:
		var angle: float = i * TAU / ring_points
		var out := Vector2(signf(cos(angle)) * pow(absf(cos(angle)), roundness), signf(sin(angle)) * pow(absf(sin(angle)), roundness))
		var spot: Vector2 = middle + aside * out.x * (float(here[3]) + wider)
		var point := Vector3(spot.x, (low + high) * 0.5 + out.y * (high - low) * 0.5, spot.y)
		var bulge: float = noise.get_noise_3dv(point) * rough * 2.0
		point += Vector3(aside.x * out.x, maxf(out.y, 0.0), aside.y * out.x) * bulge
		if wider == 0.0:
			# The ground one walks on is the land itself.
			point.y = maxf(point.y, _shape.height_at(point.x, point.z) + 0.12) if out.y < -0.3 else point.y
		points.append(point)
	return points


## The ground's own material, but reading the old heights.
func _wear_ground(ground: ShaderMaterial) -> void:
	var nothing: ImageTexture = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_R8))
	for lid: Node in find_children("Lid_*", "MeshInstance3D", false, false):
		var material: ShaderMaterial = ground.duplicate()
		material.set_shader_parameter(&"height_tex", lid.get_meta(&"heights"))
		material.set_shader_parameter(&"height_smooth_tex", lid.get_meta(&"heights"))
		# What was dug and trodden lies below, not up here.
		material.set_shader_parameter(&"bank_tex", _shape.bank_texture if lid.name == &"Lid_rock_passage" else nothing)
		material.set_shader_parameter(&"trodden_tex", nothing)
		material.set_shader_parameter(&"is_lid", 1.0)
		(lid as MeshInstance3D).material_override = material


func _rock_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/boulder.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	# The ground far below: no earth and grass creep up at the foot of these walls.
	material.set_shader_parameter(&"height_tex", ImageTexture.create_from_image(Image.create_from_data(1, 1, false, Image.FORMAT_RF, PackedFloat32Array([-9999.0]).to_byte_array())))
	material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	return material


## Blocks around the openings: earth and moss creep up at their feet.
func _block_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/boulder.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	material.set_shader_parameter(&"height_tex", _shape.height_texture)
	material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	material.set_shader_parameter(&"tumbled", 1.0)
	return material


## inwards: 1 at the beginning of a passage, -1 at its end.
func _break_edge(way: CoveredWay, metres: float, inwards: float = 1.0) -> void:
	var here: Array = way.along(metres)
	var place: Vector2 = here[0]
	var out: Vector2 = (way.along(metres + inwards)[0] as Vector2).direction_to(place)
	var low: float = maxf(ValleyShape.LEVEL + float(here[1]), _shape.water_level_at(place.x, place.y))
	var mouth := CaveMouth.new()
	if way.id == "rock_passage":
		# Stories close it: nothing loose before it, and nothing that points it out.
		mouth.fallen_count = 0
		mouth.streak_dark = 0.0
	mouth.deep = low - ValleyShape.LEVEL - float(here[1])
	add_child(mouth)
	mouth.fit(_shape, Vector3(place.x, low, place.y), out, Vector2(here[3], ValleyShape.LEVEL + float(here[2]) - low), _block_material())


## Cold light of the sky from the far end, over the shore and the water.
func _shine_in(way: CoveredWay, metres: float) -> void:
	var here: Array = way.along(metres)
	var inwards: Array = way.along(metres - 14.0)
	var from := Vector3(here[0].x, ValleyShape.LEVEL + lerpf(here[1], here[2], 0.75), here[0].y)
	var light := SpotLight3D.new()
	light.position = from
	light.basis = Basis.looking_at(Vector3(inwards[0].x, ValleyShape.LEVEL + float(inwards[1]) + 1.0, inwards[0].y) - from)
	light.light_color = Color(0.70, 0.86, 1.0)
	light.light_energy = bars_light_energy
	light.light_specular = 1.6
	light.spot_range = 26.0
	light.spot_angle = 38.0
	light.spot_attenuation = 0.8
	light.name = "BarsLight"
	add_child(light)


func _process(_delta: float) -> void:
	var light: SpotLight3D = get_node_or_null(^"BarsLight")
	var environment: Environment = get_world_3d().environment
	if light != null and environment != null:
		# As bright as the sky outside.
		light.light_energy = bars_light_energy * environment.ambient_light_color.srgb_to_linear().get_luminance() * environment.ambient_light_energy


## Along the passage a row of boxes in which the sky gives no light, no rain falls and no fog lies.
func _darken(way: CoveredWay, begins: float, ends: float, is_closed: bool) -> void:
	var gloomy := CaveGloom.new()
	gloomy.fit(way, ValleyShape.LEVEL, Vector2(begins, ends + (3.0 if is_closed else 0.0)), Vector2(day_reaches.x, 0.0 if is_closed else day_reaches.y), shimmer if way.id == "outlet" else Vector3.ZERO,
			ValleyShape.LEVEL + ValleyShape.LAKE_LEVEL if way.id == "outlet" else -1000.0)
	add_child(gloomy)
	for i: int in way.sections.size() - 1:
		var a: PackedFloat32Array = way.sections[i]
		var b: PackedFloat32Array = way.sections[i + 1]
		var from := Vector2(a[0], a[1])
		var to := Vector2(b[0], b[1])
		var middle: Vector2 = (from + to) * 0.5
		var highest: float = maxf(a[3], b[3])
		# Open to the sky here: no gloom.
		if _shape.ground_before(middle) < ValleyShape.LEVEL + highest + 1.0:
			continue
		var lowest: float = minf(a[2], b[2]) - 1.0
		var probe := ReflectionProbe.new()
		probe.interior = true
		probe.box_projection = false
		probe.intensity = 0.0
		probe.cull_mask = 0
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = gloom
		probe.ambient_color_energy = gloom_energy
		probe.blend_distance = 1.5
		probe.size = Vector3(from.distance_to(to) + 3.0, highest - lowest + 1.5, maxf(a[4], b[4]) * 2.0 + 4.0)
		probe.position = Vector3(middle.x, ValleyShape.LEVEL + (highest + lowest) * 0.5, middle.y)
		probe.rotation.y = -(to - from).angle()
		add_child(probe)
		var room := RoomZone.new()
		room.size = Vector3(absf(to.x - from.x) + 2.0, highest - lowest, absf(to.y - from.y) + 2.0)
		room.position = probe.position
		add_child(room)
