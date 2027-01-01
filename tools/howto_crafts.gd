extends Node
## Open tools/howto_crafts.tscn and press F6. Takes the moving pictures of the cards
## "How it works" for swinging, felling, rock, bow, fight, grapnel, plank, bombs and boomerang, in the lab, into
## assets/howto/. Run it again whenever figures or light have changed; choose the
## cards below. The window must be visible. Then let Godot import once.

@export var cards: Array[StringName] = [&"wrestling", &"felling", &"rock", &"bow", &"fight", &"hook", &"plank", &"bomb", &"boomerang", &"moving"]
@export var output_folder: String = "res://assets/howto"
@export var pictures: int = 8
@export var quality: float = 0.72

## Middle of the first jug on a cord in the lane of the bow.
const JUG := Vector3(3.1, 2.1, -14.4)

## Seen a little from the side, so that the back does not hide the tool, radians.
const ASIDE: float = 0.45

var _hall: LabHall
var _player: Player
var _rig: Node3D
var _made: Array[Image] = []


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	# Otherwise the buttons only count while the window holds the mouse.
	Device.kind = Device.Kind.PAD
	get_window().size = Vector2i(1280, 720)
	# The game changes scenes; this must outlive that.
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.5)
	_hall = get_tree().get_first_node_in_group(&"lab")
	for card: StringName in cards:
		_made.clear()
		await call("_film_" + card)
		_release()
		_save(card)
	get_tree().quit()


func _film_wrestling() -> void:
	_hall.lane(&"swinging").choose_version(Wrestling.WAYS[0])
	await _go(&"swinging", Vector3(0, 0, -7.4))
	Input.action_press(&"move_forward")
	while not _player.skill is Wrestling:
		await get_tree().process_frame
	Input.action_release(&"move_forward")
	var bout: Wrestling = _player.skill
	while bout.state != Wrestling.State.HOLD:
		await get_tree().process_frame
	Input.action_press(&"move_right")
	await _shot(0.05)
	await _shot(0.35)
	while not bout.other.totters():
		await get_tree().process_frame
	await _shot(0.12)
	await _tap(&"use")
	for i: int in 5:
		await _shot(0.18)
	_player.put_away()


func _film_felling() -> void:
	await _go(&"felling", Vector3(0, 0, -8.0), &"axe")
	_rig.set("yaw", ASIDE)
	for i: int in 3:
		await _tap(&"use")
		await _shot(0.16)
		if i < 2:
			await _shot(0.22)
		await _wait(0.55)
	for i: int in 3:
		await _shot(0.55)


## The largest rock but one: it bursts with the last blow.
func _film_rock() -> void:
	await _go(&"rock", Vector3(1.8, 0, -6.1), &"pickaxe")
	_rig.set("yaw", ASIDE)
	for i: int in 3:
		await _tap(&"use")
		await _shot(0.16)
		await _shot(0.32)
		if i < 2:
			await _wait(0.5)
	for i: int in 2:
		await _shot(0.22)


## A jug on a cord, and the dot that shows where the arrow goes.
func _film_bow() -> void:
	_hall.choose(&"bow", &"steady")
	await _go(&"bow", Vector3(3.6, 0, -7.4), &"bow")
	var layer: Node = _player.skill.hud
	while layer != null and not layer is CanvasLayer:
		layer = layer.get_parent()
	if layer != null:
		(layer as CanvasLayer).visible = true
	await _shot(0.0)
	Input.action_press(&"aim")
	Input.action_press(&"use")
	var eye: Camera3D = _rig.get_node(^"Arm/Camera")
	var goal: Vector3 = _hall.lane(&"bow").to_global(JUG)
	for i: int in 45:
		var to: Vector3 = goal - eye.global_position
		_rig.set("yaw", atan2(-to.x, -to.z))
		_rig.set("pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		await get_tree().process_frame
		if i % 15 == 14:
			await _shot(0.0)
	Input.action_release(&"use")
	for i: int in 4:
		await _shot(0.09)


## Against one who fights back.
func _film_fight() -> void:
	_hall.choose(&"sword", &"guard")
	await _go(&"sword", Vector3(0, 0, -19.0), &"sword")
	_hall.lane(&"sword").call(&"fight", 1)
	_player.put_at(_hall.lane(&"sword").to_global(Vector3(0, 0.05, -19.5)), 0.0)
	_player.gear.draw()
	await _wait(0.5)
	await _shot(0.0)
	for i: int in 3:
		await _tap(&"use")
		await _shot(0.14)
		await _shot(0.16)
		await _wait(0.12)
	await _shot(0.2)


## From the floor to the edge of the first block: throw, fly, hang, climb over it.
func _film_hook() -> void:
	_hall.choose(&"hook", Hooking.PULL)
	await _go(&"hook", Vector3(-4.0, 0, -5.0), &"hook")
	_player.skill.hud.visible = true
	await _aim(_hall.lane(&"hook").to_global(Vector3(-4.6, 3.6, -10.0)), 30)
	await _shot(0.0)
	Input.action_press(&"use")
	await _shot(0.05)
	Input.action_release(&"use")
	await _shot(0.12)
	await _shot(0.22)
	await _until(func() -> bool: return _player.other_way is OnRope and (_player.other_way as OnRope).state == OnRope.State.EDGE, 3.0)
	await _shot(0.35)
	Input.action_press(&"move_forward")
	await _shot(0.30)
	await _shot(0.30)
	Input.action_release(&"move_forward")
	await _until(func() -> bool: return _player.other_way == null and not _player.moves.busy() and _player.is_on_floor(), 3.0)
	await _shot(0.4)


## Up against a block, and over it.
func _film_plank() -> void:
	_hall.choose(&"plank", Plank.FREE)
	await _go(&"plank", Vector3(3.4, 0, -5.9))
	await _shot(0.0)
	await _tap(&"interact")
	await _shot(0.45)
	Input.action_press(&"move_forward")
	await _wait(0.9)
	Input.action_release(&"move_forward")
	await _shot(0.4)
	await _tap(&"interact")
	await _shot(0.14)
	await _shot(0.6)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _shot(0.7)
	await _shot(0.5)
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	await _shot(0.6)
	_hall.choose(&"plank", Plank.GAPS)


## At the feet of three people who do not mind.
func _film_bomb() -> void:
	_hall.choose(&"bomb", Bomb.FUSE)
	await _go(&"bomb", Vector3(-3.0, 0, -7.0), &"bomb")
	await _aim(_hall.lane(&"bomb").to_global(Vector3(-4.3, 0.1, -12.2)), 30)
	Input.action_press(&"use")
	await _shot(0.5)
	Input.action_release(&"use")
	await _shot(0.25)
	await _shot(0.9)
	await _shot(0.98)
	await _shot(0.07)
	await _shot(0.12)
	await _shot(0.2)
	await _shot(0.6)


## A crate heaved onto another, a beam over the gap, and a crate on the hoist.
func _film_moving() -> void:
	_hall.choose(&"moving", &"hands")
	var lane: LabLane = _hall.lane(&"moving")
	var all: Dictionary = {}
	await _go(&"moving", Vector3(-4.6, 0, -5.9), &"")
	for one: Node in (lane.get(&"_loose") as Node).get_children():
		if one is HeavyThing:
			all.get_or_add((one as HeavyThing).kind, []).append(one)
	var crates: Array = all[HeavyThing.Kind.CRATE]
	(crates[0] as Node3D).global_position = lane.to_global(Vector3(-4.6, 0.5, -9.9))
	await _wait(0.3)
	# A little from the side: seen from behind the body hides it all.
	_rig.set("yaw", 0.28)
	await _wait(0.3)
	await _shot(0.0)
	await _tap(&"interact")
	Input.action_press(&"move_forward")
	await _wait(0.55)
	await _shot(0.0)
	await _wait(0.4)
	Input.action_release(&"move_forward")
	_rig.set("yaw", 0.7)
	await _tap(&"jump")
	await _shot(0.32)
	await _wait(0.8)
	await _go(&"moving", Vector3(5.0, 1.95, -13.7), &"")
	await _tap(&"interact")
	_rig.set("yaw", 0.75)
	await _wait(0.3)
	await _tap(&"use")
	await _shot(1.0)
	await _shot(0.9)
	_hall.choose(&"moving", &"hoist")
	await _wait(0.3)
	await _go(&"moving", Vector3(-2.0, 0, -4.6), &"hoist")
	await _aim((crates[2] as Node3D).global_position, 20)
	await _shot(0.0)
	await _tap(&"use")
	await _wait(0.3)
	await _aim(lane.to_global(Vector3(-3.4, 2.4, -9.0)), 30)
	await _shot(0.2)
	await _aim((crates[0] as Node3D).global_position + Vector3.UP * 1.9, 30)
	await _shot(0.3)
	_hall.choose(&"moving", &"hands")


## Four straw men in one throw.
func _film_boomerang() -> void:
	_hall.choose(&"boomerang", Boomeranging.MARKS)
	await _go(&"boomerang", Vector3(-3.6, 0, -7.0), &"boomerang")
	_player.skill.hud.visible = true
	var straw: Array = _hall.lane(&"boomerang").get(&"_straw")
	await _aim((straw[0] as Node3D).global_position + Vector3.UP * 1.2, 20)
	Input.action_press(&"use")
	await _wait(0.25)
	for i: int in 5:
		await _aim((straw[i] as Node3D).global_position + Vector3.UP * 1.2, 16)
		if i == 1:
			await _shot(0.0)
	await _aim((straw[2] as Node3D).global_position + Vector3.UP * 0.9, 20)
	await _shot(0.0)
	Input.action_release(&"use")
	for i: int in 6:
		await _shot(0.13)


func _aim(goal: Vector3, frames: int) -> void:
	var eye: Camera3D = _rig.get_node(^"Arm/Camera")
	for i: int in frames:
		var to: Vector3 = goal - eye.global_position
		_rig.set("yaw", atan2(-to.x, -to.z))
		_rig.set("pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		await get_tree().process_frame


# --- Helpers -------------------------------------------------------------------------

func _go(lane: StringName, at: Vector3, tool: StringName = &"", yaw: float = 0.0) -> void:
	_hall.go_to(lane)
	await _wait(1.2)
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_player.put_at(_hall.lane(lane).to_global(at + Vector3.UP * 0.05), yaw)
	_rig.set("yaw", yaw)
	await _wait(0.4)
	if tool != &"":
		_player.gear.choose(tool)
		_player.gear.draw()
		await _wait(0.8)
	for one: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(one as CanvasLayer).visible = false


func _tap(key: StringName) -> void:
	Input.action_press(key)
	await _wait(0.06)
	Input.action_release(key)


## Waits, then keeps what is on the screen.
func _shot(after: float) -> void:
	await _wait(after)
	await RenderingServer.frame_post_draw
	_made.append(get_viewport().get_texture().get_image())
	await get_tree().process_frame


func _save(card: StringName) -> void:
	for i: int in _made.size():
		_made[i].resize(960, 540, Image.INTERPOLATE_LANCZOS)
		_made[i].save_webp(output_folder.path_join("%s_%d.webp" % [card, i + 1]), true, quality)
	print("saved ", card, " ", _made.size())


func _release() -> void:
	for key: StringName in [&"move_forward", &"move_right", &"aim", &"use"]:
		Input.action_release(key)


## Ends at the start of a frame: a key pressed later in it would be lost.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
