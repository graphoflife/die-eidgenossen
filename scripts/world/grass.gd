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

var _shape: TerrainShape
var _levels: Array[MultiMesh] = []
var _dense: MultiMesh
var _tiles: Array[MultiMeshInstance3D] = []
var _offsets: Array[Vector2i] = []
var _material := ShaderMaterial.new()
var _center := Vector2i(99999, 99999)
var _looked_from := Vector2.INF
## Lowest and highest ground of the tiles seen so far.
var _spans: Dictionary[Vector2i, Vector2] = {}
var _in_room: bool = false
## Which squares have any grass at all: none on paving, in yards and inside houses.
var _green: Dictionary[Vector2i, bool] = {}


func _ready() -> void:
	_shape = TerrainShape.shared()
	var material: ShaderMaterial = _material
	material.shader = GRASS_SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	DrawnGround.use(material, _shape)
	material.set_shader_parameter(&"forest_tex", _shape.forest_texture)
	material.set_shader_parameter(&"water_tex", _shape.water_texture)
	material.set_shader_parameter(&"trodden_tex", _shape.trodden_texture)
	material.set_shader_parameter(&"reed_line", _reed_line())
	material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	_make_levels()
	var ring: int = ceili(reach / tile_size)
	for z: int in range(-ring, ring + 1):
		for x: int in range(-ring, ring + 1):
			var nearest: float = _nearest_distance(Vector2i(x, z))
			if nearest > reach:
				continue
			var tile := MultiMeshInstance3D.new()
			tile.material_override = material
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tile)
			_tiles.append(tile)
			_offsets.append(Vector2i(x, z))
	Quality.changed.connect(_apply_quality)
	_apply_quality()
	_listen_to_rooms.call_deferred()


func _listen_to_rooms() -> void:
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		room.inside_changed.connect(_on_inside_changed)


func _on_inside_changed(amount: float) -> void:
	if (amount > IN_ROOM) != _in_room:
		_in_room = amount > IN_ROOM
		_apply_quality()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := Vector2(camera.global_position.x, camera.global_position.z)
	var center := Vector2i((at / tile_size).floor())
	if center != _center:
		_center = center
		_looked_from = Vector2.INF
		for i: int in _tiles.size():
			_place_tile(_tiles[i], center + _offsets[i])
	if at.distance_squared_to(_looked_from) > LOOK_AGAIN * LOOK_AGAIN:
		_looked_from = at
		_choose_detail(at)


## No more tufts than the shader keeps at the near edge of each tile.
func _choose_detail(at: Vector2) -> void:
	var furthest: float = minf(reach, Quality.values.grass_reach)
	for i: int in _tiles.size():
		var corner: Vector2 = Vector2(_center + _offsets[i]) * tile_size
		var nearest: float = maxf(at.distance_to(at.clamp(corner, corner + Vector2.ONE * tile_size)) - LOOK_AGAIN, 0.0)
		var wanted: MultiMesh = _dense if nearest < DENSE_REACH else _levels[_level_for(nearest)]
		if _tiles[i].multimesh != wanted:
			_tiles[i].multimesh = wanted
		_tiles[i].visible = nearest < furthest and _on_land(corner) and _is_green(_center + _offsets[i])


## Reeds need mild water, see data/plants.json. Height in this place.
func _reed_line() -> float:
	var per_metre: float = _shape.sea_height(1.0) - _shape.sea_height(0.0)
	return (PlantBook.of(&"reed").high - _shape.sea_height(0.0)) / per_metre


## Fewer tufts and a shorter reach on lower quality levels.
func _apply_quality() -> void:
	_material.set_shader_parameter(&"reach", minf(reach, Quality.values.grass_reach))
	var share: float = float(Quality.values.grass_share) * (share_in_room if _in_room else 1.0)
	for level: MultiMesh in _levels:
		level.visible_instance_count = mini(level.instance_count, int(tufts_per_tile * share))
	_dense.visible_instance_count = int(tufts_per_tile * share * (dense_share if Quality.level == &"high" else 1.0))
	_center = Vector2i(99999, 99999)


## Shortest possible distance from anywhere in the centre tile.
func _nearest_distance(offset: Vector2i) -> float:
	return Vector2(maxi(absi(offset.x) - 1, 0), maxi(absi(offset.y) - 1, 0)).length() * tile_size


## Share of tufts the shader keeps at a distance. Matches grass.gdshader.
func _kept_share(distance: float) -> float:
	return lerpf(1.0, 0.10, smoothstep(5.0, minf(reach, Quality.values.grass_reach) * 0.8, distance))


func _level_for(distance: float) -> int:
	return clampi(floori((1.0 - _kept_share(distance)) * DETAIL_LEVELS), 0, DETAIL_LEVELS - 1)


func _on_land(corner: Vector2) -> bool:
	return maxf(absf(corner.x + tile_size * 0.5), absf(corner.y + tile_size * 0.5)) < TerrainShape.HALF


func _place_tile(tile: MultiMeshInstance3D, cell: Vector2i) -> void:
	var corner := Vector2(cell) * tile_size
	tile.position = Vector3(corner.x, 0.0, corner.y)
	if not _spans.has(cell):
		_spans[cell] = _lowest_and_highest(corner)
	var span: Vector2 = _spans[cell]
	tile.custom_aabb = AABB(Vector3(-1.0, span.x - 3.0, -1.0), Vector3(tile_size + 2.0, span.y - span.x + 6.0, tile_size + 2.0))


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
	var plants: PackedFloat32Array = Planting.numbers(transforms, customs, Vector3.ZERO)
	_dense = Planting.fill(_make_tuft(TUFTS[0]), plants)
	for level: int in DETAIL_LEVELS:
		var count: int = ceili(tufts_per_tile * (1.0 - float(level) / DETAIL_LEVELS))
		_levels.append(Planting.fill(_make_tuft(TUFTS[floori(float(level) / LEVELS_PER_TUFT)]), plants.slice(0, count * 16)))


## Blades that rise and bend over, and a stalk with a loose plume. Every
## level draws the same tuft, only with fewer blades and pieces.
func _make_tuft(detail: Vector3i) -> ArrayMesh:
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
		if b < detail.x:
			tuft.add_piece(root, root + _along(out, tall, over, 1.0 / detail.y), across, _width(0.0), _width(1.0 / detail.y), 0.0, 1.0 / detail.y, 0.0, luck)
			for k: int in range(2, detail.y + 1):
				var t: float = float(k) / detail.y
				tuft.grow(root + _along(out, tall, over, t), across, _width(t), t, 0.0, luck)
	if detail.z > 0:
		var tall: float = blade_height * 1.45
		var lean := Vector3(0.10, 0, 0.05)
		tuft.add_piece(Vector3.ZERO, Vector3.UP * tall * 0.74 + lean * 0.6, Vector3(0.0013, 0, 0.0007), 1.0, 0.8, 0.0, 0.74, 1.0, 0.3)
		for k: int in 5 if detail.y > 2 else 2:
			var t: float = 0.70 + 0.30 * k / (5.0 if detail.y > 2 else 2.0)
			var foot: Vector3 = Vector3.UP * tall * t + lean * t * 0.8
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * 0.022 * (1.3 - t * 0.7)
			# A spindle: thin where it grows from the stalk, pointed at its end.
			var side: Vector3 = Vector3(0.0024, 0, 0).rotated(Vector3.UP, k * 1.9)
			tuft.add_piece(foot, foot + (Vector3.UP * tall * 0.10 + out) * 0.4, side, 0.25, 1.0, t, minf(t + 0.04, 1.0), 2.0, 0.3)
			tuft.grow(foot + Vector3.UP * tall * 0.10 + out, side, 0.0, minf(t + 0.10, 1.0), 2.0, 0.3)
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
