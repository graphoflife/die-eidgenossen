extends Node
## Open tools/platform_look.tscn and press F6 (needs a window): pictures of a
## platform of the lab in .godot/land_pics/, and what a frame costs at each spot.

@export var scene: String = "res://scenes/lab_meadow.tscn"
@export var tag: String = "meadow"
## Name, eye (x, height above the ground, z), target the same way, season, hour, weather, field of view.
@export var looks: Array[Array] = [
	["deck", Vector3(15.5, 1.9, 33.5), Vector3(-2, 2.6, 0), &"summer", 16.2, &"clear", 60.0],
	["tree", Vector3(2.0, 1.2, 14.0), Vector3(12.5, 4.5, -3.5), &"summer", 16.2, &"clear", 65.0],
	["edge", Vector3(4.0, 1.4, 4.0), Vector3(-10, 3.0, -12), &"summer", 16.2, &"clear", 65.0],
	["wood", Vector3(-13.0, 1.6, -12.0), Vector3(-25, 1.5, -24), &"summer", 10.0, &"clear", 65.0],
	["block", Vector3(54.0, 17.0, 60.0), Vector3(0, 1.0, 0), &"summer", 16.2, &"clear", 50.0],
	["morning", Vector3(15.5, 1.9, 33.5), Vector3(-2, 2.6, 0), &"spring", 7.2, &"valley_fog", 60.0]]
@export var settle_seconds: float = 3.0
@export var measure_frames: int = 45
## On: waits until nobody else uses the graphics chip (start it with GPU_TURNS set), so the times are true.
@export var alone: bool = true
## What each of these nodes under World costs at the look named here; empty = not asked.
@export var cost_at: Array[String] = []
## Only these looks; empty = all.
@export var only: Array[String] = []
## Only switches from this number on, to split a long measurement.
@export var first_switch: int = 0
## Everything is measured at this quality, and at `cost_at` against High.
@export var level: StringName = &"very_high":
	set(id):
		level = id
		if is_inside_tree():
			Quality.use(id)
@export var clock_file: String = "/sys/class/drm/card1/device/tile0/gt0/freq0/act_freq"
## 1536 pixels drawn and sharpened to 1920, as Medium does it.
var sharpened: bool = false:
	set(on):
		sharpened = on
		get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if on else Viewport.SCALING_3D_MODE_BILINEAR
		get_tree().root.scaling_3d_scale = 0.8 if on else 1.0

@export var parts: Array[String] = ["Forest", "Grass", "Flowers", "SmallLife", "Rocks", "Terrain", "Island"]

## Only these switches; empty = all.
@export var only_switches: Array[String] = []
## Share of the trail at which eyes and targets are given as (to the right, height above
## the ground, ahead); below 0 they are places on the map.
@export var trail_share: float = -1.0
## The two states of a switch are compared in so many rounds of ROUND_FRAMES.
@export var rounds: int = 3
const ROUND_FRAMES: int = 10
const OUT: String = "res://.godot/land_pics/"


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_go.call_deferred(Engine.get_main_loop() as SceneTree)


func _go(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Quality.use(level)
	var began: int = Time.get_ticks_msec()
	tree.change_scene_to_file(scene)
	await tree.scene_changed
	await tree.process_frame
	print("LOADED in %d ms" % (Time.get_ticks_msec() - began))
	for part: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		(part as CanvasLayer).visible = false
	var player: Node3D = tree.get_first_node_in_group(&"player")
	if player != null:
		player.visible = false
	var eye := Camera3D.new()
	eye.far = 3000.0
	add_child(eye)
	eye.make_current()
	var screen: RID = tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	await GpuTurn.take(self, alone)
	for look: Array in looks:
		if not only.is_empty() and not only.has(look[0]):
			continue
		if Season.current != look[3]:
			Season.use(look[3])
		DayClock.set_hours(look[4])
		Weather.auto_change = false
		Weather.jump_to(look[5])
		eye.fov = look[6]
		eye.global_position = _spot(look[1])
		eye.look_at(_spot(look[2]))
		await tree.create_timer(settle_seconds).timeout
		var cost: float = await _measure(tree, screen)
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png(OUT + "%s_%s.png" % [tag, look[0]])
		print("LOOK %s: GPU %.1f ms, %d draw calls, %.2f M triangles" % [look[0], cost, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0])
		if cost_at.has(look[0]):
			await _costs(tree, screen, look[0])
			sharpened = true
			for i: int in 5:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png(OUT + "%s_%s_1536.png" % [tag, look[0]])
			sharpened = false
	GpuTurn.give_back()
	tree.quit()


## Every part of the world, then shadows, sky and air: one switch at a time.
func _costs(tree: SceneTree, screen: RID, id: String) -> void:
	var world: Node = tree.current_scene.get_node("World")
	var air: Environment = (tree.root.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var sun: DirectionalLight3D = tree.root.find_children("Sun", "DirectionalLight3D", true, false)[0]
	var sky: Node = sun.get_parent()
	var switches: Array[Array] = []
	for part: String in parts:
		switches.append([part, world.get_node(part), "visible", false])
	switches.append_array([["shadows", sun, "shadow_enabled", false], ["2 instead of 4 steps of shadow", sun, "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
			["occlusion", air, "ssao_enabled", false], ["light in the air", air, "volumetric_fog_enabled", false], ["glow", air, "glow_enabled", false],
			["contrast", air, "adjustment_enabled", false], ["sky and clouds", air, "background_mode", Environment.BG_COLOR], ["far fog", sky.get_node("FogQuad"), "visible", false],
			["mist", sky.get_node("Mist"), "visible", false], ["smooth edges", tree.root, "screen_space_aa", Viewport.SCREEN_SPACE_AA_DISABLED],
			["simple instead of fine smoothing", tree.root, "screen_space_aa", Viewport.SCREEN_SPACE_AA_FXAA], ["1536 instead of 1920 pixels", tree.root, "scaling_3d_scale", 0.8],
			["1536 pixels, sharpened", self, "sharpened", true], ["High instead of very high", self, "level", &"high"]])
	var fittings: Array[Node] = world.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is PisteNet or node is PisteGate)
	if not fittings.is_empty():
		switches.append(["gates and nets", fittings, "visible", false])
	for train: Node in world.find_children("*", "SmallTrain", true, false):
		switches.append(["bridge and train", train.get_parent(), "visible", false])
	var people: Array[Node] = world.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node.get_parent() is Spectators)
	if not people.is_empty():
		switches.append(["spectators", people, "visible", false])
	for far: Node in world.find_children("*", "Node3D", true, false):
		if far is FarLand:
			switches.append(["far land", far, "visible", false])
	if world.has_node("Forest"):
		var groups: Dictionary[String, Array] = {"trees near": [], "trees far": [], "shadows of trees": [], "undergrowth": []}
		for node: Node in world.get_node("Forest").find_children("*", "MultiMeshInstance3D", true, false):
			groups[_group_of(node as MultiMeshInstance3D)].append(node)
		for group: String in groups:
			if not groups[group].is_empty():
				switches.append([group, groups[group], "visible", false])
	for one: Array in switches.slice(first_switch):
		if not only_switches.is_empty() and not only_switches.has(one[0]):
			continue
		var targets: Array = one[1] if one[1] is Array else [one[1]]
		var was: Variant = targets[0].get(one[2])
		var with := PackedFloat32Array()
		var without := PackedFloat32Array()
		# By turns, so that other programs disturb both alike.
		for round_number: int in rounds:
			await _collect(tree, screen, with)
			for target: Object in targets:
				target.set(one[2], one[3])
			await _collect(tree, screen, without)
			for target: Object in targets:
				target.set(one[2], was)
		print("COST %s, %s: %.2f of %.1f M cycles" % [id, one[0], _middle(with) - _middle(without), _middle(with)])


func _group_of(node: MultiMeshInstance3D) -> String:
	if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return "shadows of trees"
	if node.has_meta(TreeKinds.BY_DISTANCE):
		return "trees near" if node.get_meta(TreeKinds.BY_DISTANCE)[0] == TreeKinds.Shape.NEAR else "trees far"
	return "trees far" if node.visibility_range_begin > 0.0 else "undergrowth"


func _collect(tree: SceneTree, screen: RID, into: PackedFloat32Array) -> void:
	for i: int in 4 + ROUND_FRAMES:
		await tree.process_frame
		if i >= 4:
			into.append(RenderingServer.viewport_get_measured_render_time_gpu(screen) * _clock() / 1000.0)


## Million cycles of a usual frame.
func _middle(cycles: PackedFloat32Array) -> float:
	var sorted: PackedFloat32Array = cycles.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


## What a frame takes when nobody disturbs it: the time that a fifth of them reach.
func _quiet(times: PackedFloat32Array) -> float:
	var sorted: PackedFloat32Array = times.duplicate()
	sorted.sort()
	return sorted[int(sorted.size() * 0.2)]


func _measure(tree: SceneTree, screen: RID) -> float:
	var times := PackedFloat32Array()
	var clocks: float = 0.0
	for i: int in measure_frames:
		await tree.process_frame
		clocks += _clock()
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
	clocks /= measure_frames
	print("CLOCK %.0f MHz, %.1f M cycles" % [clocks, _quiet(times) * clocks / 1000.0])
	return _quiet(times)


## Clock of the graphics chip in MHz (Linux, Intel), else 0. It falls when the chip
## is hot or has little to do, then the same picture takes more milliseconds.
func _clock() -> float:
	return FileAccess.get_file_as_string(clock_file).to_float() if FileAccess.file_exists(clock_file) else 0.0


func _spot(at: Vector3) -> Vector3:
	if trail_share >= 0.0:
		var trail: PackedVector2Array = Ways.shared().trail
		var i: int = int(trail_share * trail.size())
		var ahead: Vector2 = (trail[i + 3] - trail[i]).normalized()
		var place: Vector2 = trail[i] + ahead * at.z - ahead.orthogonal() * at.x
		at = Vector3(place.x, at.y, place.y)
	return Vector3(at.x, TerrainShape.shared().height_at(at.x, at.z) + at.y, at.z)
