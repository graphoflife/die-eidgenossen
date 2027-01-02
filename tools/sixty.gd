extends "res://tools/platform_look.gd"
## Open tools/sixty_wood.tscn, sixty_valley.tscn or sixty_lake.tscn and press F6 (needs a window): what keeps a picture
## from 60 a second? Every child of World and every effect is switched off and on by turns in one run.
## Graphics in million cycles of the chip: 32.5 are one picture at 60 a second and full clock.
## The processor in ms: drawing orders (render) and the scripts (process).

## Swiss coordinates for the open land; zero = the place of `scene`.
@export var point := Vector2.ZERO
@export var year: int = 2025
## Instead of what is drawn: what the scripts cost.
@export var of_scripts: bool = false
@export var seconds_at_most: float = 65.0
@export var wait_frames: int = 3
@export var look_frames: int = 5
## Switches from first_switch up to here.
@export var last_switch: int = 99


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_window().size = Vector2i(1920, 1080)
	WorldTime.use(year)
	if point != Vector2.ZERO:
		OpenShape.choose(point)
	DirAccess.make_dir_recursive_absolute(OUT)
	super()


## What is switched: name, things, property, other value.
func _switches(tree: SceneTree) -> Array[Array]:
	var world: Node = tree.current_scene.get_node("World")
	var air: Environment = (tree.root.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var sun: DirectionalLight3D = tree.root.find_children("Sun", "DirectionalLight3D", true, false)[0]
	var sky: Node = sun.get_parent()
	var found: Array[Array] = []
	for part: Node in world.get_children() + tree.current_scene.get_children():
		if part is Node3D and part.visible and part != sky and part != world and not part.find_children("*", "GeometryInstance3D", true, false).is_empty():
			found.append([String(part.name), part, "visible", false])
	if Journey.stream != null:
		for part: Node in Journey.stream.find_children("*", "Node3D", true, false) + [Journey.stream]:
			if part.get_script() != null and part is Node3D and part.visible and part != world:
				found.append(["stream " + String(part.name), part, "visible", false])
	found.append_array([["all shadows", sun, "shadow_enabled", false], ["2 instead of 4 steps of shadow", sun, "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
			["soft change between steps of shadow", sun, "directional_shadow_blend_splits", false],
			["light in the air", air, "volumetric_fog_enabled", false], ["glow", air, "glow_enabled", false], ["contrast", air, "adjustment_enabled", false],
			["sky and clouds", air, "background_mode", Environment.BG_COLOR], ["far fog", sky.get_node("FogQuad"), "visible", false],
			["smooth edges", tree.root, "screen_space_aa", Viewport.SCREEN_SPACE_AA_DISABLED]])
	if world.has_node("Forest"):
		var groups: Dictionary[String, Array] = {"trees near": [], "trees far": [], "shadows of trees": [], "undergrowth": []}
		for node: Node in world.get_node("Forest").find_children("*", "MultiMeshInstance3D", true, false):
			groups[_group_of(node as MultiMeshInstance3D)].append(node)
		for group: String in groups:
			if not groups[group].is_empty():
				found.append([group, groups[group], "visible", false])
	return found


func _costs(tree: SceneTree, screen: RID, id: String) -> void:
	var all: Array[Array] = _switches(tree) if not of_scripts else _busy(tree)
	all = all.filter(func(one: Array) -> bool: return only_switches.is_empty() or only_switches.has(one[0])).slice(first_switch, last_switch)
	var gains: Array[PackedFloat32Array] = []
	var saved: Array[PackedFloat32Array] = []
	for one: Array in all:
		gains.append(PackedFloat32Array())
		saved.append(PackedFloat32Array())
	var usual := PackedFloat32Array()
	var busy := PackedFloat32Array()
	var began: int = Time.get_ticks_msec()
	var done: int = 0
	# One short look with and one without, all parts in turn, again and again: the clock of the chip and other programs disturb both alike.
	while done < rounds and Time.get_ticks_msec() - began < seconds_at_most * 1000.0:
		var before: Vector2 = await _look(tree, screen)
		for k: int in all.size():
			if Time.get_ticks_msec() - began > seconds_at_most * 1000.0:
				break
			var targets: Array = all[k][1] if all[k][1] is Array else [all[k][1]]
			var was: Array = targets.map(func(it: Object) -> Variant: return it.get(all[k][2]))
			for target: Object in targets:
				target.set(all[k][2], all[k][3])
			var without: Vector2 = await _look(tree, screen)
			for i: int in targets.size():
				targets[i].set(all[k][2], was[i])
			var after: Vector2 = await _look(tree, screen)
			gains[k].append((before.x + after.x) * 0.5 - without.x)
			saved[k].append((before.y + after.y) * 0.5 - without.y)
			usual.append(after.x)
			busy.append(after.y)
			before = after
		done += 1
	print("WHOLE %s %s: graphics %.1f M cycles (%.1f to %.1f), main thread %.1f ms (%.1f to %.1f), %d rounds" % [id, level, _share(usual, 0.5), _share(usual, 0.1), _share(usual, 0.9),
			_share(busy, 0.5), _share(busy, 0.1), _share(busy, 0.9), done])
	for k: int in all.size():
		print("PART %s %6.2f (%5.2f to %5.2f) M cycles, %5.2f (%5.2f to %5.2f) ms  %s" % [id, _share(gains[k], 0.5), _share(gains[k], 0.25), _share(gains[k], 0.75),
				_share(saved[k], 0.5), _share(saved[k], 0.25), _share(saved[k], 0.75), all[k][0]])


## Every script that works in each picture, all its nodes together.
func _busy(tree: SceneTree) -> Array[Array]:
	var by: Dictionary[String, Array] = {}
	for node: Node in tree.root.find_children("*", "", true, false):
		if node != self and (node.is_processing() or node.is_physics_processing()) and node.get_script() != null:
			by.get_or_add((node.get_script() as Script).resource_path.get_file(), []).append(node)
	var found: Array[Array] = []
	for file: String in by:
		found.append(["%s, %d" % [file, by[file].size()], by[file].map(func(node: Node) -> Sleeper: return Sleeper.new(node)), "awake", false])
	return found


static func _share(of: PackedFloat32Array, share: float) -> float:
	var sorted: PackedFloat32Array = of.duplicate()
	sorted.sort()
	return sorted[roundi((sorted.size() - 1) * share)] if not sorted.is_empty() else 0.0


## x = million cycles of the graphics chip, y = ms the main thread really worked, both for one picture.
func _look(tree: SceneTree, screen: RID) -> Vector2:
	for i: int in wait_frames:
		await tree.process_frame
	var cycles := PackedFloat32Array()
	var from: float = _worked()
	for i: int in look_frames:
		await tree.process_frame
		cycles.append(RenderingServer.viewport_get_measured_render_time_gpu(screen) * _clock() / 1000.0)
	return Vector2(_share(cycles, 0.5), (_worked() - from) / look_frames)


## Ms the main thread has had a processor so far (Linux): waiting does not count, nor do other programs.
func _worked() -> float:
	return FileAccess.open("/proc/self/schedstat", FileAccess.READ).get_buffer(20).get_string_from_ascii().get_slice(" ", 0).to_float() / 1e6


## Stops the scripts of a node without hiding it.
class Sleeper:
	var _node: Node
	var _process: bool
	var _physics: bool
	var awake: bool = true:
		set(on):
			awake = on
			if is_instance_valid(_node):
				_node.set_process(on and _process)
				_node.set_physics_process(on and _physics)

	func _init(node: Node) -> void:
		_node = node
		_process = node.is_processing()
		_physics = node.is_physics_processing()
