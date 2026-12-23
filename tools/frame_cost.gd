extends "res://tools/capture.gd"
## Open tools/frame_cost.tscn and press F6. Where does the graphics time go?
## Switches one part of the picture after the other off and on again, many
## times within one run, and prints what each costs. Parts overlap, so the
## numbers do not add up. Run it with nothing else on the graphics card.

@export var rounds: int = 9
## Frames to wait after a change, and frames to measure.
@export var wait_frames: int = 3
@export var look_frames: int = 3
## "things", "shadows", "effects": one after the other keeps a run short.
@export var groups: Array[String] = ["things", "shadows", "effects"]
## Only parts whose name contains one of these; empty = all.
@export var parts: Array[String] = []

## Makers that get a line of their own; all the rest is one line.
@export var makers: Array[String] = ["grass", "forest", "terrain", "sky_controller", "cloak", "flowers", "undergrowth", "dead_wood", "far_land", "backdrop", "water", "rocks", "rubble", "figure", "way_works", "breath"]

var _switches: Dictionary[String, Callable] = {}


func _measure(shot: Dictionary) -> void:
	await _set_up(shot)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_switches.clear()
	if groups.has("things"):
		_add_things()
	if groups.has("shadows"):
		_add_shadows()
	if groups.has("effects"):
		_add_effects()
	var costs: Dictionary[String, PackedFloat32Array] = {}
	var totals := PackedFloat32Array()
	var triangles: Dictionary[String, float] = {}
	# The first round only makes the engine build what it needs.
	for i: int in rounds + 1:
		var before: float = await _gpu_time()
		for part: String in _switches:
			_switches[part].call(false)
			var without: float = await _gpu_time()
			var fewer: float = _triangles()
			_switches[part].call(true)
			var after: float = await _gpu_time()
			triangles[part] = _triangles() - fewer
			if i > 0:
				var found: PackedFloat32Array = costs.get(part, PackedFloat32Array())
				found.append((before + after) * 0.5 - without)
				costs[part] = found
				totals.append(after)
			before = after
	totals.sort()
	print("FRAME %s: GPU %.1f ms (%.1f to %.1f), %d draw calls, %.2f M triangles" % [shot.name, _at(totals, 0.5), _at(totals, 0.1), _at(totals, 0.9),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0])
	var names: Array = costs.keys()
	for part: String in names:
		costs[part].sort()
	names.sort_custom(func(a: String, b: String) -> bool: return _at(costs[a], 0.5) > _at(costs[b], 0.5))
	for part: String in names:
		print("PART %6.2f ms (%5.1f to %5.1f) %5.0f k triangles  %s" % [_at(costs[part], 0.5), _at(costs[part], 0.25), _at(costs[part], 0.75), triangles[part], part])


## In thousands, all passes together.
func _triangles() -> float:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0


static func _at(sorted: PackedFloat32Array, share: float) -> float:
	return sorted[roundi((sorted.size() - 1) * share)]


func _gpu_time() -> float:
	for i: int in wait_frames:
		await get_tree().process_frame
	var viewport: RID = get_viewport().get_viewport_rid()
	var seen := PackedFloat32Array()
	for i: int in look_frames:
		await get_tree().process_frame
		seen.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	seen.sort()
	return seen[seen.size() >> 1]


func _add(part: String, turn: Callable) -> void:
	if parts.is_empty() or parts.any(func(it: String) -> bool: return part.contains(it)):
		_switches[part] = turn


## Everything drawn, sorted by the script that made it; trees by how far they are.
func _add_things() -> void:
	var made: Dictionary[String, Array] = {}
	_collect(_main, "?", made)
	for maker: String in made:
		var things: Array = made[maker]
		_add(maker, func(on: bool) -> void:
			for thing: GeometryInstance3D in things:
				thing.visible = on)


func _collect(node: Node, maker: String, into: Dictionary[String, Array]) -> void:
	var script := node.get_script() as Script
	if script != null:
		maker = script.resource_path.get_file().get_basename()
	var thing := node as GeometryInstance3D
	if thing != null and thing.is_visible_in_tree():
		var name_of: String = (maker if makers.has(maker) else "other things") + _tree_part(thing)
		if not into.has(name_of):
			into[name_of] = []
		into[name_of].append(thing)
	for child: Node in node.get_children():
		_collect(child, maker, into)


func _tree_part(thing: GeometryInstance3D) -> String:
	if thing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return " shadows only"
	var many := thing as MultiMeshInstance3D
	if many == null or many.multimesh == null:
		return ""
	if TreeKinds._near.values().has(many.multimesh.mesh):
		return " near trees"
	for group: String in TreeKinds.FAR:
		if TreeKinds.far(group) == many.multimesh.mesh:
			return " tiny trees" if group.begins_with("tiny") else " far trees"
	return ""


func _add_shadows() -> void:
	var sun: DirectionalLight3D = _main.find_child("Sun", true, false)
	var moon: DirectionalLight3D = _main.find_child("Moon", true, false)
	_add("all shadows", func(on: bool) -> void: sun.shadow_enabled = on)
	_add("moonlight", func(on: bool) -> void: moon.shadow_enabled = on)
	var far: float = sun.directional_shadow_max_distance
	_add("shadows beyond 95 m", func(on: bool) -> void:
		sun.directional_shadow_max_distance = far if on else 95.0
		sun.directional_shadow_split_1 = 0.07 if on else 0.14
		sun.directional_shadow_split_2 = 0.2 if on else 0.4)
	_add("four cascades, not two", func(on: bool) -> void:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	_add("soft change between cascades", func(on: bool) -> void: sun.directional_shadow_blend_splits = on)
	# Who throws them?
	var casters: Dictionary[String, Array] = {}
	_collect(_main, "?", casters)
	for maker: String in casters:
		var things: Array = casters[maker].filter(func(it: GeometryInstance3D) -> bool: return it.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if things.is_empty():
			continue
		_add("shadow of " + maker, func(on: bool) -> void:
			for thing: GeometryInstance3D in things:
				thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _add_effects() -> void:
	var world: Environment = (_main.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	_add("SSAO", func(on: bool) -> void: world.ssao_enabled = on)
	# What of the SSAO is the effect itself, and what drawing everything twice?
	_add("SSAO blur and full strength", func(on: bool) -> void: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 2 if on else 0, 50.0, 300.0))
	_add("glow", func(on: bool) -> void: world.glow_enabled = on)
	_add("volumetric fog", func(on: bool) -> void: world.volumetric_fog_enabled = on)
	_add("contrast", func(on: bool) -> void: world.adjustment_enabled = on)
	_add("sky", func(on: bool) -> void: world.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR)
	_add("half the pixels", func(on: bool) -> void: get_viewport().scaling_3d_scale = 1.0 if on else 0.707)
