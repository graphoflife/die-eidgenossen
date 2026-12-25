extends "res://tools/capture.gd"
## Open tools/frame_cost.tscn and press F6. Where does the graphics time go?
## Switches one part of the picture after the other off and on again, many
## times within one run, and prints what each costs. Parts overlap, so the
## numbers do not add up. Run it with nothing else on the graphics card.

@export var rounds: int = 9
## No new round after so many seconds; on a shared machine a measurement is stopped after 90.
@export var seconds_at_most: float = 60.0
## Frames to wait after a change, and frames to measure.
@export var wait_frames: int = 3
@export var look_frames: int = 3
## A copy of an older shaders/ folder, below res://: "old" then tells how much more
## or less each changed shader cost before.
@export var old_shaders: String = ""
## "things", "shadows", "effects", "old": one after the other keeps a run short.
@export var groups: Array[String] = ["things", "shadows", "effects"]
## Clock of the graphics chip in MHz (Linux, Intel). It jumps with heat and with what the
## processor does; all times are converted to full_clock. No such file = as measured.
@export var clock_file: String = "/sys/class/drm/card1/device/tile0/gt0/freq0/act_freq"
@export var full_clock: float = 1950.0
## Only parts whose name contains one of these; empty = all.
@export var parts: Array[String] = []

## Makers that get a line of their own; all the rest is one line. Empty = every script its own line.
@export var makers: Array[String] = ["grass", "forest", "terrain", "sky_controller", "cloak", "flowers", "undergrowth", "dead_wood", "far_land", "backdrop", "water", "rocks", "rubble", "figure", "way_works", "breath"]

## Scripts whose things are switched together, by the name of the line.
@export var together: Dictionary[String, PackedStringArray] = {
	"people": ["life_crowd", "figure", "cloak", "breath"],
	"houses": ["log_house", "inn", "chapel", "shelter", "inn_furniture", "yard_props", "window_glow", "swing_door", "hearth_fire", "roof_smoke", "signpost", "outbuilding", "fences"],
	"water": ["water", "shore_water", "rapids"],
	"hedges, garden trees": ["planted_trees", "hedgerows"],
	"traces, finds": ["animal_traces", "trail_marks", "finds", "footprints", "loose_stones"],
}

var _clock: float = full_clock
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
	if groups.has("old"):
		_add_old()
	var costs: Dictionary[String, PackedFloat32Array] = {}
	var totals := PackedFloat32Array()
	var triangles: Dictionary[String, float] = {}
	# The first round only makes the engine build what it needs.
	var began: int = Time.get_ticks_msec()
	for i: int in rounds + 1:
		if i > 1 and Time.get_ticks_msec() - began > seconds_at_most * 1000.0:
			break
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
	print("FRAME %s: %d rounds, GPU %.1f ms (%.1f to %.1f), %d draw calls, %.2f M triangles" % [shot.name, costs.values()[0].size(), _at(totals, 0.5), _at(totals, 0.1), _at(totals, 0.9),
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
		var clock: float = float(FileAccess.get_file_as_string(clock_file)) if FileAccess.file_exists(clock_file) else 0.0
		if clock > 0.0:
			_clock = clock
		seen.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport) * _clock / full_clock)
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
	var painted: Dictionary[Shader, Array] = {}
	_find_materials(_main, painted)
	_add("field strips", func(on: bool) -> void:
		for shader: Shader in painted:
			for material: ShaderMaterial in painted[shader]:
				if material.get_shader_parameter(&"tended_tex") != null:
					material.set_shader_parameter(&"tended", 1.0 if on else 0.0))


func _collect(node: Node, maker: String, into: Dictionary[String, Array]) -> void:
	var script := node.get_script() as Script
	if script != null:
		maker = script.resource_path.get_file().get_basename()
	var thing := node as GeometryInstance3D
	if thing != null and thing.is_visible_in_tree():
		var name_of: String = (_lump(maker) if makers.is_empty() or makers.has(maker) or _lump(maker) != maker else "other things") + _tree_part(thing)
		if not into.has(name_of):
			into[name_of] = []
		into[name_of].append(thing)
	for child: Node in node.get_children():
		_collect(child, maker, into)


func _lump(maker: String) -> String:
	for name_of: String in together:
		if together[name_of].has(maker):
			return name_of
	return maker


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


## Swaps shaders for their older copies. Minus = the old one was dearer.
func _add_old() -> void:
	var users: Dictionary[Shader, Array] = {}
	_find_materials(_main, users)
	var all: Array[Callable] = []
	for shader: Shader in users:
		var path: String = old_shaders.path_join(shader.resource_path.get_file())
		if not ResourceLoader.exists(path) or not (parts.is_empty() or parts.any(func(it: String) -> bool: return path.contains(it))):
			continue
		var older: Shader = load(path)
		var materials: Array = users[shader]
		var turn: Callable = func(on: bool) -> void:
			for material: ShaderMaterial in materials:
				material.shader = shader if on else older
		_switches["old " + path.get_file()] = turn
		all.append(turn)
	_switches["old, all together"] = func(on: bool) -> void:
		for turn: Callable in all:
			turn.call(on)


func _find_materials(node: Node, into: Dictionary[Shader, Array]) -> void:
	var thing := node as GeometryInstance3D
	if thing != null:
		var found: Array[Material] = [thing.material_override]
		var mesh: Mesh = null
		if thing is MeshInstance3D:
			mesh = (thing as MeshInstance3D).mesh
		elif thing is MultiMeshInstance3D and (thing as MultiMeshInstance3D).multimesh != null:
			mesh = (thing as MultiMeshInstance3D).multimesh.mesh
		if mesh != null:
			for i: int in mesh.get_surface_count():
				found.append(mesh.surface_get_material(i))
				if thing is MeshInstance3D:
					found.append((thing as MeshInstance3D).get_surface_override_material(i))
		for one: Material in found:
			var material := one as ShaderMaterial
			if material != null and material.shader != null and material.shader.resource_path != "":
				var list: Array = into.get_or_add(material.shader, [])
				if not list.has(material):
					list.append(material)
	for child: Node in node.get_children():
		_find_materials(child, into)


func _add_effects() -> void:
	var world: Environment = (_main.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	_add("SSAO", func(on: bool) -> void: world.ssao_enabled = on)
	# What of the SSAO is the effect itself, and what drawing everything twice?
	_add("SSAO blur and full strength", func(on: bool) -> void: RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 2 if on else 0, 50.0, 300.0))
	_add("glow", func(on: bool) -> void: world.glow_enabled = on)
	_add("volumetric fog", func(on: bool) -> void: world.volumetric_fog_enabled = on)
	_add("contrast", func(on: bool) -> void: world.adjustment_enabled = on)
	# Minus = drawing what stands behind the hills would cost so much more.
	if get_viewport().use_occlusion_culling:
		_add("hiding behind hills", func(on: bool) -> void: get_viewport().use_occlusion_culling = on)
	_add("sky", func(on: bool) -> void: world.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR)
	_add("half the pixels", func(on: bool) -> void: get_viewport().scaling_3d_scale = 1.0 if on else 0.707)
