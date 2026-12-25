extends Node
## Open tools/car_people_test.tscn and press F6, works headless. People before a
## fast car: most get away, some too late, children always. With a window it
## takes pictures into .godot/lab/.

const FOLDER: String = "res://.godot/lab/"

var _failures: int = 0
var _hall: LabHall
var _car: Car
var _eye := Camera3D.new()
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	_hall = get_tree().get_first_node_in_group(&"lab")
	add_child(_eye)
	await _wait(1.0)
	_hall.go_to(&"car")
	await _wait(0.8)
	_car = _hall.lane(&"car").get("car")
	var player := get_tree().get_first_node_in_group(&"player") as Player
	player.go_by(Driving.new(_car))
	await _wait(0.8)
	await _animals()
	await _run("grown-ups at 40 km/h", false, 11.0, 12, 0, 6)
	await _run("grown-ups at 110 km/h", false, 30.0, 12, 0, 8)
	await _run("children at 50 km/h", true, 14.0, 12, 0, 0)
	await _run("children at 125 km/h", true, 35.0, 12, 0, 0)
	print("car people test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## A hare 25 m ahead takes fright, one far behind does not.
func _animals() -> void:
	_car.put_at(_hall.lane(&"car").global_position + Vector3(9.0, 0, -8.0), 0.0)
	var world := Surroundings.new()
	world.person = Vector3(0, 900, 0)
	var before: bool = world.danger(_car.global_position + Vector3(0, 0, -25), 5.0)
	for i: int in 30:
		_car.velocity = Vector3(0, 0, -16)
		await get_tree().physics_frame
	_check(not before and world.danger(_car.global_position + Vector3(0, 0, -25), 5.0) and not world.danger(_car.global_position + Vector3(0, 0, 60), 5.0), "shy animals run before the car is there")


## One after the other on the line of the car, 14 m apart.
func _run(id: String, child: bool, pace: float, count: int, least: int, most: int) -> void:
	var lane: LabLane = _hall.lane(&"car")
	var people: Array[Figure] = []
	for i: int in count:
		var one := Figure.new()
		one.look = FigureLook.new()
		one.look.armed = false
		one.look.childlike = 1.0 if child else 0.0
		lane.add_child(one)
		# Beside the posts and the ramp of the lane.
		one.position = Vector3(9.0 + randf_range(-0.8, 0.8), 0, -34.0 - i * 13.0)
		people.append(one)
	_car.put_at(lane.global_position + Vector3(9.0, 0, -8.0), 0.0)
	var hit: Dictionary[Figure, bool] = {}
	var under: Dictionary[Figure, bool] = {}
	var pictured: bool = false
	while _car.position.z > -200.0:
		_car.velocity = Vector3(0, 0, -pace)
		await get_tree().physics_frame
		for one: Figure in people:
			if one.blow == null:
				continue
			if one.blow.is_down():
				hit[one] = true
			var off: Vector3 = _car.global_transform.affine_inverse() * one.blow.held().origin
			if absf(off.x) < 0.85 and absf(off.z) < 1.95 and not one.blow.is_down():
				under[one] = true
		if _car.position.z < -66.0 and not pictured and _has_window:
			pictured = true
			await _picture("people_" + id.replace(" ", "_").replace("/", ""), Vector3(-4.0, 3.4, 6.5), Vector3(0, 0.6, -5.0))
	_check(hit.size() >= least and hit.size() <= most, "%s: %d of %d are hit" % [id, hit.size(), count])
	if child:
		_check(under.is_empty(), "%s: the car touches none, %d" % [id, under.size()])
	_car.velocity = Vector3.ZERO
	await _wait(3.0)
	var away: int = people.filter(func(one: Figure) -> bool: return not hit.has(one) and one.blow != null and one.blow.will.wish == FigureWill.Wish.FLEE).size()
	_check(away == 0, "%s: nobody runs on once it is past, %d" % [id, away])
	for one: Figure in people:
		one.queue_free()
	await _wait(0.2)


func _picture(id: String, from: Vector3, to: Vector3) -> void:
	_eye.global_position = _car.global_transform * from
	_eye.look_at(_car.global_transform * to)
	_eye.make_current()
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + id + ".png")
	get_tree().paused = false


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
