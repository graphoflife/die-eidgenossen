extends Node3D
## Grass around the camera. A few tiles are reused and moved along; the shader
## puts every blade on the ground and thins them out with distance.

## Tufts per tile near the camera. Lower it for slow computers.
@export var tufts_per_tile: int = 1500
## So many times more right around the viewer, where every gap would show.
@export var dense_share: float = 1.7
## Share of the near grass that is drawn while the player is in a room and sees
## it only through a window.
@export var share_in_room: float = 0.2
@export var tile_size: float = 10.0
## How far grass is drawn, metres.
@export var reach: float = 70.0
## In deep snow only the tips look out. Where one races past, they need not be seen from afar
## nor stand close: 0 = as many as ever, 11 = the fewest.
@export var reach_in_snow: float = 70.0
@export_range(0, 11) var fewer_in_snow: int = 0
@export var blade_height: float = 0.42
@export var blade_width: float = 0.018
@export var blades_per_tuft: int = 6

const GRASS_SHADER: Shader = preload("res://shaders/grass.gdshader")
## Steps of thinning out, and how many of them share the same tuft.
const DETAIL_LEVELS: int = 12
const LEVELS_PER_TUFT: int = 2
## The detail of a tile is chosen again when the camera has moved so far, metres.
const LOOK_AGAIN: float = 0.75
## From here on the camera counts as being in a room, see room_zone.gd.
const IN_ROOM: float = 0.5
## Up to here the extra tufts grow. Matches grass.gdshader.
const DENSE_REACH: float = 10.0
## From near to far: blades that are drawn, pieces per blade, flowering stalk.
const TUFTS: Array[Vector3i] = [Vector3i(5, 3, 1), Vector3i(5, 2, 1), Vector3i(4, 2, 1), Vector3i(4, 1, 1), Vector3i(3, 1, 0), Vector3i(3, 1, 0)]
const PLACEMENT_SEED: int = 31
## Snow counts as deep from this cover on, 0-1.
const DEEP: float = 0.97
## In the wood tufts with a random number up to this are left, from this density of the wood on.
## Both match grass.gdshader (1 - IN_THE_WOOD_LESS, and the end of its smoothstep).
const LEFT_IN_WOOD: float = 0.20
const DEEP_WOOD: float = 0.76
## Share of tufts with a flowering stalk where most of them grow, by season.
## grass.gdshader gets them as stalk_share.
const STALKS := Vector4(0.16, 0.80, 0.42, 0.40)
const STALKS_MOST: float = 1.25
## Random number of the stalk, which decides together with its tuft.
const STALK_LUCK: float = 0.3
## Every tuft has a stalk where reeds can stand: water so far above the ground, metres.
const REEDS_FROM_TO := Vector2(-0.8, 1.2)

var _shape: TerrainShape
var _stalk_share: Vector4 = STALKS
var _levels: Array[MultiMesh] = []
var _dense: MultiMesh
## The stalks of each level, and all of them where reeds stand. The last one is
## for the dense tiles; null = no stalks at this distance.
var _stalks: Array[MultiMesh] = []
var _reeds: Array[MultiMesh] = []
var _plants: PackedFloat32Array
var _tiles: Array[MultiMeshInstance3D] = []
## One for each tile.
var _stalk_tiles: Array[MultiMeshInstance3D] = []
var _offsets: Array[Vector2i] = []
var _material := ShaderMaterial.new()
var _center := Vector2i(99999, 99999)
var _looked_from := Vector2.INF
## Lowest and highest ground of the tiles seen so far, and 1 where reeds can stand.
var _spans: Dictionary[Vector2i, Vector3] = {}
## Cells nobody has looked for water in, those being looked at, and the answers.
var _unknown: Array[Vector2i] = []
var _asked: Array[Vector2i] = []
var _dry := PackedByteArray()
var _task: int = -1
## How far the shader draws just now.
var _drawn_reach: float = -1.0
## How far it has come up in a new place, see NewGrowth.
var _grown: float = INF
var _in_room: bool = false
## The same tufts for tiles deep in the wood: only those the shader leaves there, or it would
## throw away four in five of them in every picture.
var _in_wood: Dictionary[MultiMesh, MultiMesh] = {}
## Which squares lie deep in the wood.
var _wooded: Dictionary[Vector2i, bool] = {}
## Which squares have any grass at all: none on paving, in yards and inside houses.
var _green: Dictionary[Vector2i, bool] = {}


func _ready() -> void:
	Ahead.finish(self)
	_listen_to_rooms.call_deferred()


func build_ahead() -> void:
	add_to_group(NewGrowth.GROUP)
	if _shape == null:
		_shape = TerrainShape.shared()
	if PlantStyle.painted():
		blade_height = PlantStyle.BLADE.x
		blade_width = PlantStyle.BLADE.y
		_stalk_share = PlantStyle.STALKS
	var material: ShaderMaterial = _material
	material.shader = GRASS_SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"stalk_share", _stalk_share)
	material.set_shader_parameter(&"painted_look", 1.0 if PlantStyle.painted() else 0.0)
	_read_land(material)
	material.set_shader_parameter(&"grazed", _shape.grazed)
	material.set_shader_parameter(&"grazed_too", _shape.grazed_too)
	material.set_shader_parameter(&"turf_holds", _shape.turf_holds)
	_make_levels()
	var ring: int = ceili(reach / tile_size)
	for z: int in range(-ring, ring + 1):
		for x: int in range(-ring, ring + 1):
			var nearest: float = _nearest_distance(Vector2i(x, z))
			if nearest > reach:
				continue
			_tiles.append(_new_tile())
			_stalk_tiles.append(_new_tile())
			_offsets.append(Vector2i(x, z))
	Ahead.listen(Quality.changed, _apply_quality)
	Ahead.listen(Season.changed, _on_season_changed.unbind(1))
	_apply_quality()


## What the shader has to know of the land. StreamGrass has other pictures for it.
func _read_land(material: ShaderMaterial) -> void:
	DrawnGround.use(material, _shape)
	material.set_shader_parameter(&"forest_tex", _shape.forest_texture)
	material.set_shader_parameter(&"water_tex", _shape.water_texture)
	material.set_shader_parameter(&"trodden_tex", _shape.trodden_texture)
	material.set_shader_parameter(&"tended_tex", _shape.tended_texture)
	material.set_shader_parameter(&"tended", 0.0 if _shape.tended_texture == null else 1.0)
	material.set_shader_parameter(&"reed_line", _reed_line() if _shape.has_reeds() else 0.001)
	material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	if _shape is TrueShape:
		material.set_shader_parameter(&"melt", TrueShape.MELT)
		material.set_shader_parameter(&"melt_winds", TrueShape.RAGGED)
		material.set_shader_parameter(&"pattern_zero", (_shape as TrueShape).pattern_zero())
		material.set_shader_parameter(&"tree_line", (_shape as TrueShape).tree_line)


func _new_tile() -> MultiMeshInstance3D:
	var tile := MultiMeshInstance3D.new()
	tile.material_override = _material
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	return tile


func _on_season_changed() -> void:
	_make_stalks()
	_apply_quality()


func _listen_to_rooms() -> void:
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		room.inside_changed.connect(_on_inside_changed)


func _on_inside_changed(amount: float) -> void:
	if (amount > IN_ROOM) != _in_room:
		_in_room = amount > IN_ROOM
		_apply_quality()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## No other core works for this part any more, so it can go without waiting.
func is_idle() -> bool:
	return _task < 0 or WorkerThreadPool.is_task_completed(_task)


## Looking for water takes long, so another thread does it for all new cells.
func _look_for_reeds() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for i: int in _asked.size():
			if _dry[i] == 1:
				_spans[_asked[i]].z = 0.0
		_looked_from = Vector2.INF
	if not _unknown.is_empty():
		_asked = _unknown
		_unknown = []
		_dry.resize(_asked.size())
		_task = WorkerThreadPool.add_task(func() -> void:
			for i: int in _asked.size():
				_dry[i] = 0 if _has_reeds(Vector2(_asked[i]) * tile_size) else 1)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		lay_around(camera.global_position)


## eye: in the numbers of this land. Also while the place still sleeps, see NewGrowth.
func lay_around(eye: Vector3) -> void:
	_look_for_reeds()
	_follow(eye)


## eye: in the numbers of this land.
func _follow(eye: Vector3) -> void:
	var at := Vector2(eye.x, eye.z)
	# From so high no blade is drawn: whoever flies over needs none laid out.
	if eye.y - _shape.height_at(at.x, at.y) > reach + tile_size and _center != Vector2i(99999, 99999):
		return
	var center := Vector2i((at / tile_size).floor())
	if center != _center:
		_center = center
		_looked_from = Vector2.INF
		for i: int in _tiles.size():
			_place_tile(i, center + _offsets[i])
	if at.distance_squared_to(_looked_from) > LOOK_AGAIN * LOOK_AGAIN:
		_looked_from = at
		_choose_detail(at)


## No more tufts than the shader keeps at the near edge of each tile.
func _choose_detail(at: Vector2) -> void:
	var furthest: float = minf(reach, Quality.values.grass_reach)
	var deep: bool = Weather.snow_cover_at(_shape.height_at(at.x, at.y)) > DEEP
	if deep:
		furthest = minf(furthest, reach_in_snow)
	if furthest != _drawn_reach:
		_drawn_reach = furthest
		_material.set_shader_parameter(&"reach", minf(furthest, _grown))
	for i: int in _tiles.size():
		var corner: Vector2 = Vector2(_center + _offsets[i]) * tile_size
		var nearest: float = maxf(at.distance_to(at.clamp(corner, corner + Vector2.ONE * tile_size)) - LOOK_AGAIN, 0.0)
		var level: int = DETAIL_LEVELS if nearest < DENSE_REACH else _level_for(nearest)
		if deep and level < fewer_in_snow or deep and level == DETAIL_LEVELS and fewer_in_snow > 0:
			level = fewer_in_snow
		var wanted: MultiMesh = _dense if level == DETAIL_LEVELS else _levels[level]
		var stalks: MultiMesh = (_reeds if _spans[_center + _offsets[i]].z > 0.0 else _stalks)[level]
		if _is_wooded(_center + _offsets[i]):
			wanted = _in_wood[wanted] if _in_wood[wanted] != null else wanted
			stalks = _in_wood[stalks] if stalks != null else null
		if _tiles[i].multimesh != wanted:
			_tiles[i].multimesh = wanted
		if _stalk_tiles[i].multimesh != stalks:
			_stalk_tiles[i].multimesh = stalks
		_tiles[i].visible = nearest < furthest and _on_land(corner) and _is_green(_center + _offsets[i])
		_stalk_tiles[i].visible = _tiles[i].visible and stalks != null


func grow_to(metres: float) -> void:
	_grown = metres
	_material.set_shader_parameter(&"reach", minf(_drawn_reach if _drawn_reach > 0.0 else reach, metres))


func grows_until() -> float:
	return reach


## Reeds need mild water, see data/plants.json. Height in this place.
func _reed_line() -> float:
	if not _shape.has_reeds():
		return 0.01
	var per_metre: float = _shape.sea_height(1.0) - _shape.sea_height(0.0)
	return (PlantBook.of(&"reed").high - _shape.sea_height(0.0)) / per_metre


## Fewer tufts and a shorter reach on lower quality levels.
func _apply_quality() -> void:
	var share: float = float(Quality.values.grass_share) * (share_in_room if _in_room else 1.0)
	for level: MultiMesh in _levels:
		level.visible_instance_count = mini(level.instance_count, int(tufts_per_tile * share))
	_dense.visible_instance_count = int(tufts_per_tile * share * (dense_share if Quality.level in [&"high", &"very_high"] else 1.0))
	for level: int in DETAIL_LEVELS + 1:
		var tufts: int = (_dense if level == DETAIL_LEVELS else _levels[level]).visible_instance_count
		for stalks: MultiMesh in [_stalks[level], _reeds[level]]:
			if stalks != null:
				stalks.visible_instance_count = _count_below(stalks, float(tufts) / tufts_per_tile)
	_in_wood.clear()
	for tufts: MultiMesh in _levels + _stalks + _reeds + ([_dense] as Array[MultiMesh]):
		if tufts != null and not _in_wood.has(tufts):
			_in_wood[tufts] = _few_of(tufts)
	_center = Vector2i(99999, 99999)


## Those of the drawn tufts that stand in the wood too.
func _few_of(tufts: MultiMesh) -> MultiMesh:
	var all: PackedFloat32Array = tufts.buffer
	var few := PackedFloat32Array()
	var drawn: int = tufts.instance_count if tufts.visible_instance_count < 0 else tufts.visible_instance_count
	for at: int in range(0, drawn * 16, 16):
		if all[at + 13] <= LEFT_IN_WOOD + 0.002:
			few.append_array(all.slice(at, at + 16))
	return null if few.is_empty() else Planting.fill(tufts.mesh, few)


## Is the wood dense in every corner of the square?
func _is_wooded(cell: Vector2i) -> bool:
	if not _wooded.has(cell):
		var woods: Image = _shape.forest_image
		var found: bool = woods != null
		if found:
			var per_metre: float = woods.get_width() / (TerrainShape.HALF * 2.0)
			var low := Vector2i(((Vector2(cell) * tile_size + Vector2.ONE * TerrainShape.HALF) * per_metre - Vector2.ONE * 0.5).floor())
			var high := Vector2i(((Vector2(cell + Vector2i.ONE) * tile_size + Vector2.ONE * TerrainShape.HALF) * per_metre + Vector2.ONE * 0.5).floor())
			var last: Vector2i = woods.get_size() - Vector2i.ONE
			for y: int in range(low.y, high.y + 1):
				for x: int in range(low.x, high.x + 1):
					found = found and woods.get_pixelv(Vector2i(x, y).clamp(Vector2i.ZERO, last)).r >= DEEP_WOOD
		_wooded[cell] = found
	return _wooded[cell]


## Shortest possible distance from anywhere in the centre tile.
func _nearest_distance(offset: Vector2i) -> float:
	return Vector2(maxi(absi(offset.x) - 1, 0), maxi(absi(offset.y) - 1, 0)).length() * tile_size


## Share of tufts the shader keeps at a distance. Matches grass.gdshader.
func _kept_share(distance: float) -> float:
	return lerpf(1.0, 0.10, smoothstep(5.0, minf(reach, Quality.values.grass_reach) * 0.8, distance))


func _level_for(distance: float) -> int:
	return clampi(floori((1.0 - _kept_share(distance)) * DETAIL_LEVELS), 0, DETAIL_LEVELS - 1)


func _on_land(corner: Vector2) -> bool:
	return maxf(absf(corner.x + tile_size * 0.5), absf(corner.y + tile_size * 0.5)) < _shape.half


func _place_tile(i: int, cell: Vector2i) -> void:
	var corner := Vector2(cell) * tile_size
	if not _spans.has(cell):
		var heights: Vector2 = _lowest_and_highest(corner)
		# With all stalks until another thread has looked for water.
		_spans[cell] = Vector3(heights.x, heights.y, 1.0)
		_unknown.append(cell)
	var span: Vector3 = _spans[cell]
	var box := AABB(Vector3(-1.0, span.x - 3.0, -1.0), Vector3(tile_size + 2.0, span.y - span.x + 6.0, tile_size + 2.0))
	for tile: MultiMeshInstance3D in [_tiles[i], _stalk_tiles[i]]:
		tile.position = Vector3(corner.x, 0.0, corner.y)
		tile.custom_aabb = box


## Rather once too often: where the ground is anywhere near the water line.
func _has_reeds(corner: Vector2) -> bool:
	const STEP: float = 1.25
	var near_water: bool = false
	var shallow: bool = false
	for z: int in roundi(tile_size / STEP) + 1:
		for x: int in roundi(tile_size / STEP) + 1:
			var at: Vector2 = corner + Vector2(x, z) * STEP
			near_water = near_water or _shape.is_wet(at.x, at.y, -REEDS_FROM_TO.x)
			shallow = shallow or not _shape.is_wet(at.x, at.y, -REEDS_FROM_TO.y)
	return near_water and shallow


func _lowest_and_highest(corner: Vector2) -> Vector2:
	var span := Vector2(INF, -INF)
	for z: int in 3:
		for x: int in 3:
			var y: float = _shape.height_at(corner.x + x * tile_size * 0.5, corner.y + z * tile_size * 0.5)
			span = Vector2(minf(span.x, y), maxf(span.y, y))
	return span


## Matches grass.gdshader: nothing grows closer than this to where people walk.
func _is_green(cell: Vector2i) -> bool:
	const BARE: float = 0.3
	if not _green.has(cell):
		var found: bool = false
		for z: int in range(0, int(tile_size) + 1):
			for x: int in range(0, int(tile_size) + 1):
				var at: Vector2 = Vector2(cell) * tile_size + Vector2(x, z)
				if _shape.trodden_distance(at.x, at.y) > BARE and _shape.building_distance(at.x, at.y) > 0.0:
					found = true
					break
			if found:
				break
		_green[cell] = found
	return _green[cell]


func _make_levels() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = PLACEMENT_SEED
	var transforms: Array[Transform3D] = []
	var customs: Array[Color] = []
	for i: int in int(tufts_per_tile * dense_share):
		var size: float = rng.randf_range(0.65, 1.3)
		transforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size),
				Vector3(rng.randf() * tile_size, 0.0, rng.randf() * tile_size)))
		customs.append(Color(float(i) / tufts_per_tile, rng.randf(), rng.randf(), 0.0))
	_plants = Planting.numbers(transforms, customs, Vector3.ZERO)
	_dense = Planting.fill(_make_tuft(TUFTS[0], true), _plants)
	for level: int in DETAIL_LEVELS:
		_levels.append(Planting.fill(_make_tuft(_detail_of(level), true), _plants.slice(0, _count_of(level) * 16)))
	_reeds = _stalks_up_to(1.0)
	_make_stalks()


func _make_stalks() -> void:
	_stalks = _stalks_up_to(Season.pick(_stalk_share.x, _stalk_share.y, _stalk_share.z, _stalk_share.w) * STALKS_MOST)


## Stalks only for the tufts that can have one: in spring that is one in five.
func _stalks_up_to(share: float) -> Array[MultiMesh]:
	var chosen := PackedFloat32Array()
	var ends := PackedInt32Array()  # numbers chosen up to each tuft
	for at: int in range(0, _plants.size(), 16):
		ends.append(chosen.size())
		if fposmod(_plants[at + 14] * 5.17 + STALK_LUCK, 1.0) <= share + 0.001:
			chosen.append_array(_plants.slice(at, at + 16))
	ends.append(chosen.size())
	var result: Array[MultiMesh] = []
	var meshes: Dictionary[Vector3i, ArrayMesh] = {}
	for level: int in DETAIL_LEVELS + 1:
		var detail: Vector3i = _detail_of(level)
		if detail.z == 0:
			result.append(null)
			continue
		if not meshes.has(detail):
			meshes[detail] = _make_tuft(detail, false)
		result.append(Planting.fill(meshes[detail], chosen.slice(0, ends[_count_of(level)])))
	return result


## The level after the last one belongs to the dense tiles.
func _detail_of(level: int) -> Vector3i:
	return TUFTS[0 if level == DETAIL_LEVELS else floori(float(level) / LEVELS_PER_TUFT)]


func _count_of(level: int) -> int:
	return int(tufts_per_tile * dense_share) if level == DETAIL_LEVELS else ceili(tufts_per_tile * (1.0 - float(level) / DETAIL_LEVELS))


## How many of these plants come before this place in the order of thinning out.
func _count_below(plants: MultiMesh, order: float) -> int:
	var low: int = 0
	var high: int = plants.instance_count
	while low < high:
		var middle: int = (low + high) >> 1
		if plants.get_instance_custom_data(middle).r < order:
			low = middle + 1
		else:
			high = middle
	return low


## Blades that rise and bend over, or their stalk with a loose plume. Every
## level draws the same tuft, only with fewer blades and pieces.
func _make_tuft(detail: Vector3i, blades: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = PLACEMENT_SEED
	var tuft := Tuft.new()
	for b: int in blades_per_tuft:
		var angle: float = TAU * b / blades_per_tuft + rng.randf_range(-0.5, 0.5)
		var out := Vector3(cos(angle), 0, sin(angle))
		# The blade turns while it rises, as real ones do.
		var across: Vector3 = Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) * blade_width * 0.5
		var tall: float = blade_height * rng.randf_range(0.55, 1.15)
		var root: Vector3 = out * rng.randf_range(0.01, 0.15)
		var over: float = rng.randf_range(0.16, 0.62)
		var luck: float = rng.randf()
		if blades and b < detail.x:
			tuft.add_piece(root, root + _along(out, tall, over, 1.0 / detail.y), across, _width(0.0), _width(1.0 / detail.y), 0.0, 1.0 / detail.y, 0.0, luck)
			for k: int in range(2, detail.y + 1):
				var t: float = float(k) / detail.y
				tuft.grow(root + _along(out, tall, over, t), across, _width(t), t, 0.0, luck)
	if not blades:
		var tall: float = blade_height * 1.45
		var lean := Vector3(0.10, 0, 0.05)
		tuft.add_piece(Vector3.ZERO, Vector3.UP * tall * 0.74 + lean * 0.6, Vector3(0.0013, 0, 0.0007), 1.0, 0.8, 0.0, 0.74, 1.0, STALK_LUCK)
		for k: int in 5 if detail.y > 2 else 2:
			var t: float = 0.70 + 0.30 * k / (5.0 if detail.y > 2 else 2.0)
			var foot: Vector3 = Vector3.UP * tall * t + lean * t * 0.8
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * 0.022 * (1.3 - t * 0.7)
			# A spindle: thin where it grows from the stalk, pointed at its end.
			var side: Vector3 = Vector3(0.0024, 0, 0).rotated(Vector3.UP, k * 1.9)
			tuft.add_piece(foot, foot + (Vector3.UP * tall * 0.10 + out) * 0.4, side, 0.25, 1.0, t, minf(t + 0.04, 1.0), 2.0, STALK_LUCK)
			tuft.grow(foot + Vector3.UP * tall * 0.10 + out, side, 0.0, minf(t + 0.10, 1.0), 2.0, STALK_LUCK)
	return tuft.commit()


static func _along(out: Vector3, tall: float, over: float, t: float) -> Vector3:
	return out * tall * over * t * t + Vector3.UP * tall * (t - 0.32 * over * t * t)


static func _width(t: float) -> float:
	return (0.62 + 0.76 * t * (1.0 - t) * 2.0) * (1.0 - t * t * t)


## The triangles of one tuft. The line of the stem goes into CUSTOM0, see
## grass.gdshader.
class Tuft:
	var vertices := PackedVector3Array()
	var stems := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()

	var indices := PackedInt32Array()

	func add_piece(low: Vector3, high: Vector3, across: Vector3, wide_low: float, wide_high: float, from: float, to: float, kind: float, luck: float) -> void:
		var first: int = vertices.size()
		_add_corner(low, across, -wide_low, from, kind, luck)
		_add_corner(low, across, wide_low, from, kind, luck)
		_finish_piece(first, high, across, wide_high, to, kind, luck)

	## Goes on from the last piece, whose upper corners it shares.
	func grow(high: Vector3, across: Vector3, wide_high: float, to: float, kind: float, luck: float) -> void:
		_finish_piece(vertices.size() - 2, high, across, wide_high, to, kind, luck)

	func _finish_piece(first: int, high: Vector3, across: Vector3, wide_high: float, to: float, kind: float, luck: float) -> void:
		var next: int = vertices.size()
		_add_corner(high, across, -wide_high, to, kind, luck)
		indices.append_array(PackedInt32Array([first, next, first + 1]))
		if wide_high > 0.001:
			_add_corner(high, across, wide_high, to, kind, luck)
			indices.append_array(PackedInt32Array([first + 1, next, next + 1]))

	func _add_corner(stem: Vector3, across: Vector3, wide: float, along: float, kind: float, luck: float) -> void:
		vertices.append(stem + across * wide)
		stems.append_array([stem.x, stem.z, 0.0, 0.0])
		uvs.append(Vector2(0.5 + 0.5 * signf(wide), along))
		kinds.append(Vector2(kind, luck))

	func commit() -> ArrayMesh:
		var normals := PackedVector3Array()
		normals.resize(vertices.size())
		normals.fill(Vector3.UP)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_CUSTOM0] = stems
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = kinds
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return mesh
