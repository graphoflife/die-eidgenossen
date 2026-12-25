extends "res://tools/capture.gd"
## Open tools/cost_check.tscn and press F6. Hides one group of things after the
## other and prints how much graphics time each one costs. Measures only the
## first shot in `only`. Run it alone, with nothing else running.

## Groups to test: file names of the scripts that make the things; with
## "shadow:" before the name only the shadows they throw.
@export var suspects: Array[String] = ["terrain.gd", "grass.gd", "forest.gd", "flowers.gd", "undergrowth.gd", "dead_wood.gd", "rocks.gd", "inn.gd", "trail_marks.gd", "animal_traces.gd", "figure.gd"]
## Each group is switched off and on so often; the middle value counts. The
## speed of a laptop changes all the time, one long look is not enough.
@export var rounds: int = 9
## Whole steps of the picture to switch off as well: sun_shadow, moon_shadow, ssao, haze (volumetric
## fog), glow, edges (screen-space smoothing), half (half the picture size: shows what the pixels cost), culling (a negative cost = it helps).
@export var steps: Array[String] = ["sun_shadow", "ssao", "haze", "glow", "edges", "half", "culling"]
## Prints the biggest things each script draws: triangles, and whether they throw shadows.
@export var list_biggest: int = 0
@export var seconds_per_look: float = 0.22
## The clock of a laptop's chip falls when other programs are busy. Where it can be
## read, all times are given as if the chip ran at this clock, MHz.
@export var full_clock: float = 1950.0


func _measure(shot: Dictionary) -> void:
	await _set_up(shot)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var groups: Dictionary = {}
	_collect(_main, "?", groups)
	if suspects.is_empty():
		suspects.assign(groups.keys())
	if list_biggest > 0:
		_print_biggest(groups)
	var costs: Dictionary = {}
	var totals: Array[float] = []
	for i: int in rounds:
		var before: float = await _gpu_time()
		for maker: String in suspects + steps:
			if not groups.has(maker.trim_prefix("shadow:")) and not steps.has(maker):
				continue
			_switch(maker, groups, false)
			var without: float = await _gpu_time()
			_switch(maker, groups, true)
			var after: float = await _gpu_time()
			if not costs.has(maker):
				costs[maker] = [] as Array[float]
			(costs[maker] as Array[float]).append((before + after) * 0.5 - without)
			totals.append(after)
			before = after
	totals.sort()
	print("%s: GPU %.1f ms with everything (%.1f to %.1f)" % [shot.name, totals[totals.size() >> 1], totals[totals.size() >> 3], totals[(totals.size() * 7) >> 3]])
	for maker: String in costs:
		var found: Array[float] = costs[maker]
		found.sort()
		print("COST %5.2f ms (%.1f to %.1f)  %s" % [found[found.size() >> 1], found[found.size() >> 2], found[(found.size() * 3) >> 2], maker])


func _switch(maker: String, groups: Dictionary, on: bool) -> void:
	var view: Viewport = get_viewport()
	var air: Environment = view.get_camera_3d().get_world_3d().environment
	match maker:
		"sun_shadow", "moon_shadow":
			var sky: Node = _main.get_node("Sky")
			for light: Node in sky.find_children("*", "DirectionalLight3D", true, false):
				if (String(light.name).to_lower().contains("moon")) == (maker == "moon_shadow"):
					(light as DirectionalLight3D).shadow_enabled = on
		"ssao":
			air.ssao_enabled = on
		"haze":
			air.volumetric_fog_enabled = on
		"glow":
			air.glow_enabled = on
		"edges":
			view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED
		"culling":
			view.use_occlusion_culling = on
		"half":
			view.scaling_3d_scale = 1.0 if on else 0.5
		_:
			for thing: Node3D in groups[maker.trim_prefix("shadow:")]:
				if not maker.begins_with("shadow:"):
					thing.visible = on
				elif thing is GeometryInstance3D:
					_switch_shadow(thing as GeometryInstance3D, on)


func _switch_shadow(thing: GeometryInstance3D, on: bool) -> void:
	if thing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or thing.has_meta(&"hidden_shadow"):
		thing.visible = on
		thing.set_meta(&"hidden_shadow", true)
	elif not on and thing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		thing.set_meta(&"shadow", thing.cast_shadow)
		thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif on and thing.has_meta(&"shadow"):
		thing.cast_shadow = thing.get_meta(&"shadow")


func _print_biggest(groups: Dictionary) -> void:
	var rows: Array[Array] = []
	for maker: String in groups:
		var triangles: int = 0
		var things: int = 0
		var throwing: int = 0
		for thing: Node3D in groups[maker]:
			var many := thing as MultiMeshInstance3D
			var one := thing as MeshInstance3D
			var mesh: Mesh = many.multimesh.mesh if many != null and many.multimesh != null else (one.mesh if one != null else null)
			if mesh == null:
				continue
			var drawn: GeometryInstance3D = thing
			var away: float = maxf(get_viewport().get_camera_3d().global_position.distance_to(drawn.global_transform * drawn.get_aabb().get_center()) - drawn.get_aabb().size.length() * 0.5, 0.0)
			if drawn.visibility_range_end > 0.0 and away > drawn.visibility_range_end:
				continue
			var count: int = (many.multimesh.instance_count if many.multimesh.visible_instance_count < 0 else many.multimesh.visible_instance_count) if many != null else 1
			var shadow: bool = drawn.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and away < 190.0
			for i: int in mesh.get_surface_count():
				@warning_ignore("integer_division")
				triangles += count * (mesh.surface_get_array_index_len(i) if mesh is ArrayMesh and mesh.surface_get_array_index_len(i) > 0 else (mesh as ArrayMesh).surface_get_array_len(i) if mesh is ArrayMesh else 6) / 3
			things += 1
			throwing += int(shadow)
		rows.append([triangles, maker, things, throwing])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for row: Array in rows.slice(0, list_biggest):
		print("DRAWS %6.2f M triangles, %4d things in reach, %4d throw shadows  %s" % [float(row[0]) / 1e6, row[2], row[3], row[1]])


## Everything drawn, sorted by the script that made it.
func _collect(node: Node, maker: String, into: Dictionary) -> void:
	var script := node.get_script() as Script
	if script != null:
		maker = script.resource_path.get_file()
	# Parts without a script of their own may carry a name.
	maker = node.get_meta(&"maker", maker)
	var thing := node as VisualInstance3D
	if thing != null and thing.is_visible_in_tree():
		if not into.has(maker):
			into[maker] = [] as Array[Node3D]
		(into[maker] as Array[Node3D]).append(thing)
	for child: Node in node.get_children():
		_collect(child, maker, into)


func _gpu_time() -> float:
	var viewport: RID = get_viewport().get_viewport_rid()
	await get_tree().create_timer(0.07).timeout
	var sum: float = 0.0
	var frames: int = 0
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < (seconds_per_look - 0.07) * 1000.0:
		await get_tree().process_frame
		var clock: float = _gpu_clock()
		sum += RenderingServer.viewport_get_measured_render_time_gpu(viewport) * (clock / full_clock if clock > 0.0 else 1.0)
		frames += 1
	return sum / frames
