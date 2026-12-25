extends Node
## Open tools/life_meet.tscn and press F6. Goes to a place, waits for an animal
## and photographs it where it lives. Needs a real window.

## kind | x | z | season | hour | distance, metres | degrees from its front | eye height, metres | seconds to wait
## and, if wanted: | lick, getup, look (at the viewer), mob (crows chase it), sit (on a post) or boat (followed by gulls)
@export var meets: PackedStringArray = ["cows|-203|60|spring|10|5|60|1.6|4"]
@export var place: StringName = &"entlebuch_1478"
@export var save_to: String = "user://life_meet.png"
@export var columns: int = 2
@export var cell := Vector2i(960, 540)
@export var fov: float = 45.0

var _camera := Camera3D.new()
var _sheet: Image
var _followed: Animal
var _side: float = 0.0
## The way it looked at first: the camera stays there when it turns its head.
var _side_from := Vector3.ZERO


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_window().size = cell
	Weather.auto_change = false
	DayClock.running = false
	Quality.use(&"high")
	var main: Node = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(main)
	(main.get_node("DebugPanel") as CanvasLayer).visible = false
	Weather.jump_to(&"clear")
	_camera.fov = fov
	_camera.far = 20000.0
	add_child(_camera)
	_camera.make_current()
	_sheet = Image.create(cell.x * columns, cell.y * ceili(float(meets.size()) / columns), false, Image.FORMAT_RGB8)
	var life: SmallLife = main.get_node("World/SmallLife")
	var player: CharacterBody3D = main.get_node("Player")
	for i: int in meets.size():
		await _meet(meets[i].split("|"), life, player, Vector2i(i % columns, floori(float(i) / columns)) * cell)
	_sheet.save_png(save_to)
	print(save_to, " OK")
	get_tree().quit()


func _meet(wish: PackedStringArray, life: SmallLife, player: CharacterBody3D, corner: Vector2i) -> void:
	Season.use(StringName(wish[3]))
	DayClock.set_hours(float(wish[4]))
	var land: TerrainShape = TerrainShape.shared()
	var from := Vector3(float(wish[1]), 0.0, float(wish[2]))
	from.y = maxf(land.height_at(from.x, from.z), land.water_level_at(from.x, from.z)) + 2.0
	# Nobody stands around who could frighten them.
	player.global_position = from + Vector3(0, 300, 0)
	player.set_physics_process(false)
	_camera.global_position = from
	_camera.rotation = Vector3.ZERO
	var kind: LifeKind = life.kinds.get(StringName(wish[0]))
	if kind == null:
		print("no kind ", wish[0])
		return
	_followed = null
	_side_from = Vector3.ZERO
	_side = float(wish[6])
	var act: String = wish[9] if wish.size() > 9 else ""
	if act == "mob":
		kind.set(&"mobbed", 1.0)
	for i: int in 40:
		_camera.rotation.y = i * 0.7
		if i % 4 == 0:
			life.sense.arrive_again()
		await get_tree().create_timer(0.4).timeout
		if not kind.animals.is_empty():
			break
	if kind.animals.is_empty():
		print("not met: ", wish[0])
		return
	if act == "boat":
		await _follow_boat(wish, player, land)
	else:
		await _wait_with(kind, wish, float(wish[8]), act, player)
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(cell.x, cell.y)
	_sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, cell), corner)
	if kind.animals.is_empty():
		print("met, but gone: ", wish[0])
		return
	var animal: Animal = _shown(kind)
	print("met %s, %d of them, %.0f m above the sea, state %d, group of %d, leaving %s, %.1f m from the camera, in view %s" % [wish[0], kind.animals.size(), land.sea_height(animal.at.y), animal.state, animal.group.members.size(), animal.leaving, animal.at.distance_to(_camera.global_position), _camera.is_position_in_frustum(animal.at)])


## The one in the picture, as long as it is there; else the first one that is not on its way out; or one that sits.
func _shown(kind: LifeKind, sitting: bool = false) -> Animal:
	if _followed in kind.animals and not _followed.gone and (not sitting or _followed.state == Gulls.SIT):
		return _followed
	for animal: Animal in kind.animals:
		if sitting and animal.state == Gulls.SIT:
			return animal
	# The male of a pair is the first look.
	for animal: Animal in kind.animals:
		if animal.skin == 0 and not animal.leaving and not animal.gone:
			return animal
	for animal: Animal in kind.animals:
		if not animal.leaving and not animal.gone:
			return animal
	return kind.animals[0]


## The camera goes along with this animal.
func _wait_with(kind: LifeKind, wish: PackedStringArray, seconds: float, act: String, player: CharacterBody3D) -> void:
	if act == "sit":
		# Until one has found a post.
		kind.set(&"rests", 1.0)
		for i: int in 240:
			if kind.animals.any(func(one: Animal) -> bool: return one.state == Gulls.SIT):
				break
			await get_tree().create_timer(0.25).timeout
	var begin: float = Time.get_ticks_msec()
	var end: float = Time.get_ticks_msec() + seconds * 1000.0
	var side: float = deg_to_rad(float(wish[6]))
	while Time.get_ticks_msec() < end and not kind.animals.is_empty():
		var animal: Animal = _shown(kind, act == "sit")
		_followed = animal
		_let(animal, act, (Time.get_ticks_msec() - begin) / 1000.0, seconds)
		if act == "look":
			player.global_position = _camera.global_position - Vector3.UP * 1.2
			player.visible = false
		var middle: Vector3 = animal.at + Vector3.UP * kind.length_of(animal) * 0.35
		if not act in ["look", "lick"] or _side_from == Vector3.ZERO:
			_side_from = animal.ahead()
		var out: Vector3 = _side_from.rotated(Vector3.UP, side) * float(wish[5])
		var eye: Vector3 = animal.at + out
		eye.y = maxf(animal.at.y, TerrainShape.shared().height_at(eye.x, eye.z)) + float(wish[7])
		# In steps: a jump of the viewer would call up new animals.
		_camera.global_position = _camera.global_position.move_toward(eye, 30.0)
		if _camera.global_position != eye:
			begin = Time.get_ticks_msec()
			end = begin + seconds * 1000.0
		_camera.look_at(middle)
		await get_tree().process_frame


## Keeps an animal at what the picture is about.
func _let(animal: Animal, act: String, now: float, seconds: float) -> void:
	match act:
		"lick":
			animal.state = Herd.LICK
			# Towards the camera.
			animal.luck = 0.9 if _side > 0.0 else 0.1
			animal.left = 5.0
		"look":
			animal.state = Herd.LOOK
			animal.left = 5.0
		"getup":
			# Lies first; the last moments show how it rises.
			animal.state = Herd.LIE if now < seconds - 0.65 else Herd.LOOK
			animal.left = 5.0
		"mob":
			animal.group.age = 6.0 + now


## Rows across the lake with the gulls behind.
func _follow_boat(wish: PackedStringArray, player: CharacterBody3D, land: TerrainShape) -> void:
	var boat := get_tree().get_first_node_in_group(Gulls.BOATS) as Node3D
	if boat == null:
		print("no boat here")
		return
	boat.process_mode = Node.PROCESS_MODE_DISABLED
	var from := Vector3(float(wish[1]), 0.0, float(wish[2]))
	from.y = land.water_level_at(from.x, from.z)
	var way := Vector3(-1, 0, 0.3).normalized()
	var begin: float = Time.get_ticks_msec()
	var side: float = deg_to_rad(float(wish[6]))
	while Time.get_ticks_msec() < begin + float(wish[8]) * 1000.0:
		var at: Vector3 = from + way * 1.6 * (Time.get_ticks_msec() - begin) / 1000.0
		boat.global_transform = Transform3D(Basis.looking_at(way), at)
		player.global_position = at + Vector3.UP * RowingBoat.SEAT.y
		player.rotation.y = atan2(-way.x, -way.z)
		_camera.global_position = at + way.rotated(Vector3.UP, side) * float(wish[5]) + Vector3.UP * float(wish[7])
		_camera.look_at(at + Vector3.UP * 1.6 - way * 2.0)
		await get_tree().process_frame
