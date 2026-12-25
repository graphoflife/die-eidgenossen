extends Node
## Open tools/title_test.tscn in a real window. Opens the title again and again for
## about a minute and looks for infinite pixels in the picture before it goes to the
## screen: once everything behind the men was black with white seams. The cause was
## the map of shadows, read before it had been drawn, see mountain_shadow.gd.
## Also says how long the picture stood still meanwhile. Things made once per program
## start are only new in the first round: start the test several times.

@export var seconds: float = 60.0
## Pictures looked at after each start.
@export var looks: int = 14
## The title leaves out the fog that knows shadows. On here = with it, to compare.
@export var with_shadowed_fog: bool = false
## To check the test itself: a lamp of infinite strength. It must fail then.
@export var break_it: bool = false
## Fresh pictures on the graphics card hold whatever stood in that memory before.
## So the memory is filled with infinite values and given back before each start:
## whatever is used before it has been drawn for the first time shows at once.
@export var spoil_memory: bool = true
@export var spoiled_pictures: int = 60
## Prints the state of the maps of shadows while the place is built.
@export var say_maps: bool = false
@export var window := Vector2i(960, 540)

var _tree: SceneTree
var _starts: int = 0
var _broken: int = 0
var _longest: int = 0
var _last: int = 0


func _ready() -> void:
	Options.for_tools = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_window().size = window
	process_priority = 1000
	_tree = get_tree()
	get_parent().remove_child.call_deferred(self)
	await _tree.process_frame
	_run.call_deferred()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	_longest = maxi(_longest, now - _last)
	_last = now
	if with_shadowed_fog and _tree.current_scene is Node and _tree.current_scene.get("stage") != null:
		var environment: Environment = _tree.current_scene.stage.light.get("_environment")
		if environment != null:
			environment.volumetric_fog_enabled = true


func _run() -> void:
	_tree.root.add_child(self)
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await _start()
	print("title_test: %d ok, %d failed" % [_starts - _broken, _broken])
	_tree.quit(1 if _broken > 0 else 0)


func _start() -> void:
	if spoil_memory:
		await _spoil()
	_last = Time.get_ticks_msec()
	_longest = 0
	var began: int = _last
	_tree.change_scene_to_file("res://scenes/title.tscn")
	await _tree.process_frame
	await _tree.process_frame
	var stage: TitleStage = _tree.current_scene.stage
	var frames: int = 0
	while not stage.is_ready_now():
		await _tree.process_frame
		if say_maps and stage.place != null and stage.place.is_inside_tree():
			frames += 1
			if frames < 12 or frames % 10 == 0:
				print("      frame %d (%d): %s" % [frames, Engine.get_process_frames() % 5, _maps(stage)])
	var took: int = Time.get_ticks_msec() - began
	if say_maps:
		print("      maps when the picture opens: ", _maps(stage))
	stage.camera.compositor = BadPixels.all()
	if break_it:
		stage.light.get("_glow").light_energy = INF
	_starts += 1
	for i: int in looks:
		await RenderingServer.frame_post_draw
		var found: PackedStringArray = []
		for effect: BadPixels in stage.camera.compositor.compositor_effects:
			if effect.bad > 0:
				found.append("%s %d of %d from %s" % [effect.stage, effect.bad, effect.seen, effect.corner])
		if not found.is_empty():
			_broken += 1
			print("FAIL  start %d, look %d: %s" % [_starts, i, ", ".join(found)])
			await _search(stage)
			break
	print("start %d: picture after %.1f s, longest stand-still %d ms, %d pixels looked at" % [_starts, took / 1000.0, _longest, (stage.camera.compositor.compositor_effects[2] as BadPixels).seen])
	stage.camera.compositor = null
	_tree.change_scene_to_packed(_nothing())
	for i: int in 4:
		await _tree.process_frame


func _spoil() -> void:
	var picture := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBAF)
	picture.fill(Color(INF, INF, INF, 1.0))
	picture.convert(Image.FORMAT_RGBAH)
	var all: Array[ImageTexture] = []
	for i: int in spoiled_pictures:
		all.append(ImageTexture.create_from_image(picture))
	await RenderingServer.frame_post_draw
	all.clear()
	for i: int in 3:
		await RenderingServer.frame_post_draw


## The maps of shadows, see mountain_shadow.gd: [near, with clouds, far, with clouds].
func _maps(stage: TitleStage) -> String:
	var map := stage.place.get_node_or_null(^"Sky/MountainShadow") as SubViewport
	if map == null:
		return "not there yet"
	var bad: PackedStringArray = []
	for one: SubViewport in [map, map.get("_cloud_map"), map.get("_wide"), (map.get("_wide") as Node).get("_cloud_map")]:
		bad.append(str(BadPixels.in_picture(one.get_texture().get_image())))
	return "/".join(bad)


## What goes away when one thing after the other is switched off?
func _search(stage: TitleStage) -> void:
	_tree.root.get_texture().get_image().save_png("res://.godot/ui_pics/title_broken_%d.png" % _starts)
	var sky: Node = stage.place.get_node("Sky")
	print("      bad places in the maps of shadows: ", _maps(stage))
	for i: int in 5:
		await RenderingServer.frame_post_draw
	print("      5 pictures later: ", _state(stage))
	var environment: Environment = stage.light.get("_environment")
	(sky.get_node("FogQuad") as Node3D).visible = false
	for i: int in 3:
		await RenderingServer.frame_post_draw
	print("      without the haze: ", _state(stage))
	environment.volumetric_fog_enabled = not environment.volumetric_fog_enabled
	for i: int in 3:
		await RenderingServer.frame_post_draw
	print("      shadowed fog now %s: %s" % [environment.volumetric_fog_enabled, _state(stage)])


func _state(stage: TitleStage) -> String:
	var parts: PackedStringArray = []
	for effect: BadPixels in stage.camera.compositor.compositor_effects:
		parts.append("%s %d" % [effect.stage, effect.bad])
	return ", ".join(parts)


func _nothing() -> PackedScene:
	var empty := PackedScene.new()
	var node := Node.new()
	empty.pack(node)
	node.free()
	return empty
