class_name FarLand
extends Node3D
## The real land from the border of the place to the horizon, in its true size.
## A flat net, coarser with distance, that the shader lifts to the real
## heights. It costs the same everywhere on the map.

## Squares along one side of each net. Each net is twice as wide as the one inside it.
## Seconds until the glaciers of a place go out for whoever leaves it.
@export var ice_fades: float = 1.5
@export var cells: int = 384
@export var tiles: int = 8          ## each net is cut into so many tiles per side, for culling
@export var finest_cell: float = 8.0
@export var nets: int = 8
@export var near_side: float = 12800.0   ## side of the square with the finest relief, metres
@export var near_pixels: int = 4096
@export var relief_fades: float = 1.5  ## seconds until the relief out of the measured heights is wholly there

## Inside or outside of the national border, by tools/cover/make_country.py, and its metres.
const COUNTRY: Texture2D = preload("res://data/land/switzerland.png")
const COUNTRY_SIZE := Vector2(384000.0, 256000.0)
## Everybody of this kind in the scene, see below().
const GROUP: StringName = &"far_land"
## Brighter than 1, or it is grey on the screen; much brighter, and it glows over the land.
const PAPER_WHITE: float = 1.75
const PAPER_WIDE: float = 4000000.0
const PAPER_BELOW: float = 600.0     ## metres under y = 0, below all land
const SHADER: Shader = preload("res://shaders/far_land.gdshader")
const TALLEST: float = 4400.0
## Nets every 2 and 4 m right below a flier, where TrueHeights knows the land: cells along one side.
const FINE_CELLS: int = 160
const FINE_CELL: float = 2.0
const FINE_BELOW: float = 700.0     ## metres over the ground
const SHARP_CELL: float = 8.0       ## metres between two points on a summit, see _sharpen()
const DEEPEST: float = 3500.0       ## far land sinks behind the round earth
const UNDER: float = 50.0           ## so deep it ducks below the place and its lakes

var _shape: TrueShape
var _land: SwissLand
var _material := ShaderMaterial.new()
## The fine relief comes from the measured heights, or is just being painted out of them.
var _relief_is_true: bool = false
var _relief_fades: Tween
var _near_wanted: bool = false
## The nets hang here, so that they can follow whoever flies.
var _nets := Node3D.new()
## Swiss coordinates of x = 0, z = 0.
var _zero := Vector2.ZERO
var _net: PlaneMesh
## Tiles of the finest net that the place itself covers.
var _missing := PackedVector2Array()
## Hills that hide what lies behind them, as long as one stands on the ground.
var _hills: LandOccluder
## On a journey the land under the tiles changes.
var _is_aloft: bool = false
## Another land is taking the place of the one shown, see change_land().
var _changing: Tween
## The middle picture of another land fades in within so many seconds once its relief is painted; 0 = none is due.
var _comes_in: float = 0.0
## Finer tiles over far summits; they stay where they were built.
var _sharp: Array[MeshInstance3D] = []
var _true: TrueLayers
var _cover: CoverLayers
## Whoever is painted by the cover maps: this land, and the ground of the place, see Terrain.
var _painted: Array[ShaderMaterial] = []
var _fine_net := Vector3.ZERO
var _fine: Node3D
var _last := Vector3.ZERO
## What far_ground.gdshaderinc needs. The cover maps are told by CoverLayers.
const SHARED: Array[StringName] = [&"middle_heights", &"middle_lakes", &"wide_lakes", &"near_relief", &"middle_relief", &"wide_relief",
	&"alps_heights", &"alps_frame", &"alps_lakes", &"alps_relief",
	&"next_relief", &"middle_frame", &"wide_frame", &"near_side", &"near_middle", &"next_middle", &"next_share", &"middle_share", &"smooth_wide",
	&"pattern_zero", &"larches_rule", &"has_cover", &"snow_lines", &"tree_line", &"ice_share", &"ice_map",
	&"true_layers", &"true_tiles", &"true_corner", &"true_counts", &"modelled", &"modelled_count"]
## Seconds since all pictures of a place where one stands have come in.
var _rests: float = 0.0


## Those below this node. By group: to search a whole place takes 10 ms.
static func below(place: Node) -> Array[Node]:
	return place.get_tree().get_nodes_in_group(GROUP).filter(func(one: Node) -> bool: return place.is_ancestor_of(one))


func _ready() -> void:
	add_to_group(GROUP)
	Ahead.finish(self)
	_paint_reliefs()


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_land = _shape.land
	_zero = _shape.zero
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _shape.zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, _shape.zero)
	_material.shader = SHADER
	_painted.append(_material)
	for id: StringName in [&"middle_heights", &"wide_heights", &"middle_lakes", &"wide_lakes"]:
		_material.set_shader_parameter(id, _land.get(id))
	AlpsLand.give(_material, _zero)
	_material.set_shader_parameter(&"alps_lakes", AlpsLand.lakes)
	_material.set_shader_parameter(&"has_cover", _land.has_cover)
	WaterMaterial.give_patterns(_material)
	WaterMaterial.give_place(_material, _shape)
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()
	_material.set_shader_parameter(&"larches_rule", _shape.larches)
	_material.set_shader_parameter(&"lakes_freeze_above", _shape.lakes_freeze_above)
	if _land.ice != null:
		_material.set_shader_parameter(&"ice_map", ImageTexture.create_from_image(_land.ice))
		_material.set_shader_parameter(&"ice_share", 1.0)
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"middle_frame", middle)
	_material.set_shader_parameter(&"wide_frame", wide)
	_material.set_shader_parameter(&"pattern_zero", _shape.pattern_zero())
	_material.set_shader_parameter(&"half_place", TerrainShape.HALF)
	if _shape.shores.has_lake:
		_material.set_shader_parameter(&"lakes_dug", ShoreWater.REACH)
		add_child(ShoreWater.new())
	elif not _shape.shores.rivers.is_empty():
		add_child(ShoreWater.new())
	_build_nets()
	set_process(_is_mapped())
	# Without a window there is nothing to hide, and the engine complains.
	if DisplayServer.get_name() != "headless":
		_hills = LandOccluder.new()
		_hills.build(_shape)
		add_child(_hills)
	for summit: Array in Regions.find(TerrainShape.place).get("summits", []):
		_sharpen(_shape.from_swiss(Vector2(summit[0], summit[1])), summit[2])


## The finest one is made for each place, the others serve the whole country.
func _paint_reliefs() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _shape.zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, _shape.zero)
	_material.set_shader_parameter(&"near_side", 1.0)  # not before it is there
	_near_wanted = true
	_paint_relief(&"middle_relief", true, middle, _land.middle.get_size(), _land.middle_heights, middle, 25.0)
	_paint_relief(&"wide_relief", true, wide, SwissLand.WIDE.get_size(), _land.wide_heights, wide, 100.0)
	var alps: Vector4 = AlpsLand.frame(_shape.zero)
	_paint_relief(&"alps_relief", true, alps, AlpsLand.HEIGHTS.get_size(), AlpsLand.heights, alps, AlpsLand.STEP)
	_paint_relief(&"near_relief", false, Vector4(-near_side * 0.5, -near_side * 0.5, near_side, near_side), Vector2i(near_pixels, near_pixels), _land.middle_heights, middle, 25.0, wide if _land.is_big_map() else Vector4.ZERO)


func _paint_relief(id: StringName, keep: bool, square: Vector4, pixels: Vector2i, heights: Texture2D, frame: Vector4, spacing: float, wide := Vector4.ZERO) -> void:
	var painted: SwissLand = _land
	LandRelief.paint(self, _land, id, keep, square, pixels, heights, frame, spacing, TrueShape.pattern_of(_zero), func(picture: Texture2D) -> void:
		# Whoever has left, or has a better one already, keeps that.
		if id == &"near_relief" and (not _near_wanted or _relief_is_true):
			return
		# Another land has taken over meanwhile: this is no picture of it.
		if id == &"middle_relief" and painted != _land:
			return
		_material.set_shader_parameter(id, picture)
		if id == &"middle_relief":
			_let_middle_in()
		if id == &"near_relief" and _near_wanted:
			_material.set_shader_parameter(&"near_middle", Vector2.ZERO)
			_material.set_shader_parameter(&"near_side", near_side)
		share_pictures(), wide)


## The maps say what lies around every place, or the mountains would change as soon as one leaves it.
func _is_mapped() -> bool:
	return CoverMap.is_wanted and DisplayServer.get_name() != "headless"


func _process(delta: float) -> void:
	if _is_aloft or not _is_mapped():
		set_process(false)
		return
	_follow_cover(Vector3.ZERO, delta)
	var heights_lie: bool = not _stands_on_known()
	if not heights_lie:
		_serve_true()
		_true.follow(Vector3.ZERO, Vector3.ZERO, _zero, delta)
		heights_lie = _true.is_complete()
		if heights_lie and not _relief_is_true:
			_relief_is_true = true
			_paint_true_relief()
	# The last ones still fade in.
	_rests = _rests + delta if _cover.is_complete() and heights_lie else 0.0
	if _rests > 1.5:
		set_process(false)


## The fine relief once more, now out of the measured heights: painted in strips, so that no picture takes
## long, and faded in.
func _paint_true_relief() -> void:
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _shape.zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, _shape.zero)
	var was_softly: bool = LandRelief.softly
	LandRelief.softly = true
	LandRelief.paint(self, _land, &"near_true", false, Vector4(-near_side * 0.5, -near_side * 0.5, near_side, near_side), Vector2i(near_pixels, near_pixels),
			_land.middle_heights, middle, SwissLand.MIDDLE_STEP, TrueShape.pattern_of(_zero), _fade_true_relief, wide, _true)
	LandRelief.softly = was_softly


func _fade_true_relief(picture: Texture2D) -> void:
	if not _near_wanted or _is_aloft:
		return
	_material.set_shader_parameter(&"next_relief", picture)
	_material.set_shader_parameter(&"next_middle", Vector2.ZERO)
	_relief_fades = create_tween()
	_relief_fades.tween_method(func(share: float) -> void:
		_material.set_shader_parameter(&"next_share", share)
		share_pictures(), 0.0, 1.0, relief_fades)
	_relief_fades.tween_callback(func() -> void:
		_material.set_shader_parameter(&"near_relief", picture)
		_material.set_shader_parameter(&"near_middle", Vector2.ZERO)
		_material.set_shader_parameter(&"near_side", near_side)
		_material.set_shader_parameter(&"next_share", 0.0)
		share_pictures())


## The measured heights lie around the place, see TrueShape._prepare(); inside its square its own ones stay.
func _stands_on_known() -> bool:
	return _shape.known != null and TrueLayers.are_there()


func _serve_true() -> void:
	if _true == null:
		_true = TrueLayers.new()
		add_child(_true)
		_true.serve(_material)


func _follow_cover(at: Vector3, delta: float) -> void:
	share_pictures()
	if _cover == null:
		_cover = CoverLayers.new()
	_cover.follow(at, _zero, _painted, delta)


## The fine relief that a flier brings along serves until the own one is painted.
func take_relief(from: FarLand) -> void:
	if _is_mapped() and from._cover != null:
		_cover = from._cover.hand_over()
		from._cover = null
	if _true == null and from._true != null and from.zero() == _zero and _stands_on_known():
		_true = from._true
		from._true = null
		_true.reparent(self)
		_true.leave_out(from.material())
		_true.serve(_material)
	# Without a window nothing is painted at all.
	var there: Variant = _material.get_shader_parameter(&"near_side")
	var brought: Variant = from.material().get_shader_parameter(&"near_side")
	if there == null or brought == null or from.near_side != near_side or from.zero() != _zero or there >= near_side:
		return
	for id: StringName in [&"near_relief", &"near_middle", &"near_side"]:
		_material.set_shader_parameter(id, from.material().get_shader_parameter(id))


func _build_nets() -> void:
	add_child(_nets)
	@warning_ignore("integer_division")
	var width: int = cells / tiles
	var net := PlaneMesh.new()
	net.size = Vector2(width, width)
	net.subdivide_width = width - 1
	net.subdivide_depth = width - 1
	for level: int in nets:
		var cell: float = finest_cell * pow(2.0, level)
		var side: float = width * cell
		for row: int in tiles:
			for column: int in tiles:
				var at := Vector2(column + 0.5 - tiles * 0.5, row + 0.5 - tiles * 0.5) * side
				# The middle belongs to the finer nets, or to the place itself.
				var hole: float = cells * cell * 0.25 if level > 0 else TerrainShape.HALF - finest_cell
				if maxf(absf(at.x), absf(at.y)) + side * 0.5 > hole:
					_add_tile(net, at, cell)
				elif level == 0:
					_missing.append(at)
	_net = net


## A finer tile over one far summit: a net of 64 metres cuts the tip off a mountain
## like the Matterhorn. It lies over the coarse net, whose chords run inside the ridges.
func _sharpen(summit: Vector2, half: float) -> void:
	var tile := MeshInstance3D.new()
	var net := PlaneMesh.new()
	net.size = Vector2.ONE * 2.0 * half
	net.subdivide_width = int(2.0 * half / SHARP_CELL) - 1
	net.subdivide_depth = net.subdivide_width
	tile.mesh = net
	tile.material_override = _material
	tile.position = Vector3(summit.x, 0.0, summit.y)
	tile.custom_aabb = AABB(Vector3(-half, -DEEPEST, -half), Vector3(2.0 * half, DEEPEST + TALLEST, 2.0 * half))
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.set_instance_shader_parameter(&"net", Vector2(SHARP_CELL, 2000000.0))
	add_child(tile)
	_sharp.append(tile)


func _add_tile(net: PlaneMesh, at: Vector2, cell: float, below: Node3D = _nets, across: int = cells) -> void:
	var width: float = net.size.x
	var tile := MeshInstance3D.new()
	tile.mesh = net
	tile.material_override = _material
	tile.position = Vector3(at.x, 0.0, at.y)
	tile.scale = Vector3(cell, 1.0, cell)
	# The fine nets move along: their tiles fit everywhere, and nobody needs to look.
	var span: Vector2 = Vector2(-DEEPEST, TALLEST) if _is_aloft or below == _fine else _lowest_and_highest(at, width * cell)
	tile.custom_aabb = AABB(Vector3(-width * 0.5, span.x, -width * 0.5), Vector3(width, span.y - span.x, width))
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.set_instance_shader_parameter(&"net", Vector2(cell, across * cell * 0.5))
	below.add_child(tile)


## Of the land in one tile, so that a tile behind a hill need not be drawn.
func _lowest_and_highest(at: Vector2, side: float) -> Vector2:
	const LOOKS: int = 12
	var span := Vector2(INF, -INF)
	for row: int in LOOKS + 1:
		for column: int in LOOKS + 1:
			var x: float = at.x + (float(column) / LOOKS - 0.5) * side
			var z: float = at.y + (float(row) / LOOKS - 0.5) * side
			var height: float = _land.height_at(_shape.zero.x + x, _shape.zero.y - z) - TrueShape.SEA_LEVEL_OF_ZERO
			var sunk: float = (x * x + z * z) * TrueShape.DROP
			span = Vector2(minf(span.x, height - sunk), maxf(span.y, height - sunk))
	# Land between the spots looked at may be higher, as steep as a wall at most.
	var between: float = minf(side / LOOKS * 0.7, 500.0)
	return Vector2(span.x - between - UNDER, span.y + between)


# --- Seen from a journey, high above -------------------------------------------

## The place in the middle is gone: the far land goes on there.
func fill_middle() -> void:
	_is_aloft = true
	if _hills != null:
		_hills.queue_free()
		_hills = null
	fit_everywhere()
	_material.set_shader_parameter(&"half_place", 0.0)
	close_hole()


## The land goes on below the place too, but ducks away while that stands.
func close_hole() -> void:
	for at: Vector2 in _missing:
		_add_tile(_net, at, finest_cell)
	_missing.clear()


## The nets are about to move along with somebody: boxes that fit the hills of one spot would hide the
## tiles over other hills, and one looks through the ground into the next valley.
func fit_everywhere(below: Node3D = _nets) -> void:
	for tile: MeshInstance3D in below.get_children():
		var box: AABB = tile.custom_aabb
		box.position.y = -DEEPEST
		box.size.y = DEEPEST + TALLEST
		tile.custom_aabb = box


## Does every tile reach from the lowest to the highest land? Else some vanish once the nets have moved.
func fits_everywhere() -> bool:
	return _nets.get_children().all(func(tile: MeshInstance3D) -> bool: return tile.custom_aabb.position.y <= -DEEPEST and tile.custom_aabb.end.y >= TALLEST)


func material() -> ShaderMaterial:
	return _material


func zero() -> Vector2:
	return _zero


func land() -> SwissLand:
	return _land


## The nets follow a flier, in steps of the coarsest cell so that no hill moves.
func follow(at: Vector3) -> void:
	_follow_true(at)
	var step: float = finest_cell * pow(2.0, nets - 1)
	var middle := Vector3(roundf(at.x / step) * step, 0.0, roundf(at.z / step) * step)
	if middle != _nets.position:
		_nets.position = middle
		_material.set_shader_parameter(&"net_middle", Vector2(middle.x, middle.z))


## The measured heights every 2 m and more, if they are there, see TrueHeights.
func _follow_true(at: Vector3) -> void:
	if DisplayServer.get_name() != "headless" and CoverMap.is_wanted:
		_follow_cover(at, maxf(get_process_delta_time(), 0.001))
	if _true == null:
		if not TrueLayers.are_there():
			return
		_serve_true()
	if _fine == null:
		_build_fine_nets()
	var delta: float = maxf(get_process_delta_time(), 0.001)
	var way: Vector3 = (at - _last) / delta
	_last = at
	_true.follow(at, way if way.length() < 700.0 else Vector3.ZERO, _zero, delta)
	var ground: float = TrueHeights.shared().height_if_there(_zero.x + at.x, _zero.y - at.z)
	_fine.visible = not is_nan(ground) and at.y + TrueShape.SEA_LEVEL_OF_ZERO - ground < FINE_BELOW and _true.has_faded_in()
	var step: float = FINE_CELL * 32.0
	_fine.position = Vector3(roundf(at.x / step) * step, 0.0, roundf(at.z / step) * step)
	var net := Vector3(_fine.position.x, _fine.position.z, FINE_CELLS * FINE_CELL if _fine.visible else 0.0)
	if net != _fine_net:
		_fine_net = net
		_material.set_shader_parameter(&"fine_net", net)


## Home again: the place stands on the coarser heights, so the land around it does too.
func leave_true() -> void:
	var home := TerrainShape.shared() as TrueShape
	var stays: bool = home != null and home.known != null
	if _true != null and not stays:
		_true.queue_free()
		_true = null
	if _fine != null:
		_fine.queue_free()
		_fine = null
	if not stays:
		_material.set_shader_parameter(&"true_counts", 0.0)
	_fine_net = Vector3.ZERO
	_material.set_shader_parameter(&"fine_net", Vector3.ZERO)


## From now on StreamRelief brings the fine relief: a picture of the place that is still being painted comes too late.
func give_up_near() -> void:
	_near_wanted = false
	# The moving one uses the same places in the shader: what still fades in is there at once.
	if _relief_fades != null and _relief_fades.is_running():
		_relief_fades.custom_step(relief_fades + 1.0)


func true_layers() -> TrueLayers:
	return _true


## The ground of the place shows the same rock and rubble as the land around it.
func paint_also(ground: ShaderMaterial) -> void:
	_painted.append(ground)
	share_pictures()


## Near its border the ground of the place is painted by the rule of the land around it, out of the same pictures.
func share_pictures() -> void:
	for ground: ShaderMaterial in _painted:
		if ground == _material:
			continue
		for id: StringName in SHARED:
			var value: Variant = _material.get_shader_parameter(id)
			if not is_same(ground.get_shader_parameter(id), value):
				ground.set_shader_parameter(id, value)


func cover_layers() -> CoverLayers:
	return _cover


func _build_fine_nets() -> void:
	_fine = Node3D.new()
	add_child(_fine)
	@warning_ignore("integer_division")
	var width: int = FINE_CELLS / tiles
	var net := PlaneMesh.new()
	net.size = Vector2(width, width)
	net.subdivide_width = width - 1
	net.subdivide_depth = width - 1
	for level: int in 2:
		var cell: float = FINE_CELL * (1 << level)
		for row: int in tiles:
			for column: int in tiles:
				var at := Vector2(column + 0.5 - tiles * 0.5, row + 0.5 - tiles * 0.5) * width * cell
				if level == 0 or maxf(absf(at.x), absf(at.y)) > FINE_CELLS * cell * 0.25:
					_add_tile(net, at, cell, _fine, FINE_CELLS)


func _apply_quality() -> void:
	WaterMaterial.give_steps(_material)


## What was set for the one place does not hold for the whole country.
func forget_place() -> void:
	for id: StringName in [&"absorb", &"deep_color", &"shallow_color"]:
		_material.set_shader_parameter(id, null)
	# Softly, or the glaciers behind would go out in one picture.
	if is_inside_tree() and _material.get_shader_parameter(&"ice_share") != null:
		create_tween().tween_property(_material, ^"shader_parameter/ice_share", 0.0, ice_fades)
	else:
		_material.set_shader_parameter(&"ice_share", 0.0)
	_material.set_shader_parameter(&"tree_line", TrueShape.WOODS_END)
	_material.set_shader_parameter(&"larches_rule", 0.0)
	_material.set_shader_parameter(&"snow_lines", null)


## Painted lakes instead of the real water around a place.
func leave_water() -> void:
	_material.set_shader_parameter(&"lakes_dug", 0.0)
	for tile: MeshInstance3D in _sharp:
		tile.queue_free()
	_sharp.clear()
	for child: Node in get_children():
		if child is ShoreWater:
			child.queue_free()


## x = 0, z = 0 becomes another point of the country.
## keeps_near: whoever flies on takes the fine relief along, see StreamRelief.
func move_zero(to: Vector2, keeps_near: bool = false) -> void:
	_zero = to
	if not keeps_near:
		_near_wanted = false
		_material.set_shader_parameter(&"near_side", 1.0)
	_material.set_shader_parameter(&"middle_frame", SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, to))
	_material.set_shader_parameter(&"wide_frame", SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, to))
	_material.set_shader_parameter(&"alps_frame", AlpsLand.frame(to))
	_material.set_shader_parameter(&"pattern_zero", TrueShape.pattern_of(to))
	_material.set_shader_parameter(&"wave_zero", TrueShape.pattern_of(to))
	_frame_country()
	leave_water()


## The same for a flier who looks on: the middle picture melts into the wide heights, and out of those
## comes the one of the other land, once its relief is there. The fine relief close by stays all the time:
## without it a wall would change its look twice.
func change_land(to: SwissLand, seconds: float) -> void:
	if _changing != null:
		_changing.kill()
	_comes_in = 0.0
	var now: Variant = _material.get_shader_parameter(&"middle_share")
	_changing = create_tween()
	_changing.tween_method(_share_middle, now if now is float else 1.0, 0.0, seconds)
	_changing.tween_callback(func() -> void:
		_comes_in = seconds
		use_land(to, true)
		# Without a window nothing is painted at all.
		if DisplayServer.get_name() == "headless":
			_let_middle_in())


func _share_middle(value: float) -> void:
	_material.set_shader_parameter(&"middle_share", value)


func _let_middle_in() -> void:
	if _comes_in <= 0.0:
		return
	_changing = create_tween()
	_changing.tween_method(_share_middle, 0.0, 1.0, _comes_in)
	_comes_in = 0.0


## The big map instead of the small square of one place. Call under a cloud.
## keeps_near: the fine relief of the land close by still holds, it is the same land.
func use_land(to: SwissLand, keeps_near: bool = false) -> void:
	# The relief of the same square in another year stays until the new one is painted.
	var same_square: bool = to.corner == _land.corner
	_land = to
	_near_wanted = false
	if not keeps_near:
		_material.set_shader_parameter(&"near_side", 1.0)
	for id: StringName in [&"middle_heights", &"wide_heights", &"middle_lakes", &"wide_lakes"]:
		_material.set_shader_parameter(id, _land.get(id))
	_material.set_shader_parameter(&"has_cover", _land.has_cover)
	forget_place()
	if not same_square:
		_material.set_shader_parameter(&"middle_relief", null)
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _zero)
	_material.set_shader_parameter(&"middle_frame", middle)
	if DisplayServer.get_name() != "headless":
		_paint_relief(&"middle_relief", true, middle, _land.middle.get_size(), _land.middle_heights, middle, 25.0)


## Seen from high above: flat, so that lines and signs lie exactly on it, with
## clearer colours.
func go_aloft() -> void:
	_material.set_shader_parameter(&"round_earth", 0.0)
	_material.set_shader_parameter(&"aloft", 1.0)
	_material.set_shader_parameter(&"country", COUNTRY)
	_material.set_shader_parameter(&"abroad_white", PAPER_WHITE)
	_frame_country()
	_lay_paper()


## The white goes on where the nets end, as far as one can see.
func _lay_paper() -> void:
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * PAPER_WIDE
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(PAPER_WHITE, PAPER_WHITE, PAPER_WHITE).linear_to_srgb()
	plane.material = white
	sheet.mesh = plane
	sheet.position.y = -PAPER_BELOW
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


## Where the picture of the country lies, seen from the point that is now zero.
func _frame_country() -> void:
	_material.set_shader_parameter(&"country_frame", Vector4(TrueHeights.CORNER.x - _zero.x, _zero.y - TrueHeights.CORNER.y, COUNTRY_SIZE.x, COUNTRY_SIZE.y))


## Shadows of small clouds: x, z, half the side, strength.
func shade(puffs: PackedVector4Array) -> void:
	puffs.resize(FlightClouds.MOST)
	_material.set_shader_parameter(&"puffs", puffs)
