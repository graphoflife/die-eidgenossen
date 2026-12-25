class_name PisteYard
extends Node3D
## Skiing in 2026 on the practice piste: a race with gates, nets and blue lines,
## and the same slope for people who just want to glide.

var ground: PracticeGround
var race := Race.new()


func _init(practice: PracticeGround) -> void:
	ground = practice


func _enter_tree() -> void:
	SkiSnow.lay(PisteSlope.snow)


func _exit_tree() -> void:
	SkiSnow.take_away(PisteSlope.snow)


func _ready() -> void:
	add_to_group(&"piste_yard")
	var ribbon: PisteRibbon = PisteRibbon.along(PisteSlope.middle, -14.0, 470.0, PisteSlope.HALF_WIDE + 2.0, PisteSlope.snow)
	_blue_lines(ribbon)
	ribbon.finish()
	add_child(ribbon)
	race.middle = PisteSlope.middle
	race.from = PisteSlope.START
	race.to = PisteSlope.FINISH
	add_child(race)
	# Metres down, metres aside of the middle.
	var places: Array[Vector2] = [Vector2(56, -4.0), Vector2(98, 5.0), Vector2(140, -3.0), Vector2(181, 1.0), Vector2(226, 5.5), Vector2(268, -4.5), Vector2(294, 0.0), Vector2(350, -5.0), Vector2(390, 4.5)]
	for i: int in places.size():
		race.add_gate(places[i].x, places[i].y, i % 2 == 1, 4.2)
	_nets()
	_arch(PisteSlope.START - 2.0, "start")
	_arch(PisteSlope.FINISH, "finish")
	var top: Vector2 = PisteSlope.middle(2.0)
	ground.add_station(&"piste_race", top + Vector2(-5.0, 0.0), 180.0, SkiTexts.of("race_title"), SkiTexts.of("race_offer"), func() -> void: start(true))
	ground.add_station(&"piste_free", top + Vector2(5.0, 0.0), 180.0, SkiTexts.of("free_title"), SkiTexts.of("free_offer"), func() -> void: start(false))
	var foot: Vector2 = PisteSlope.middle(456.0)
	ground.add_station(&"piste_lift", foot + Vector2(11.0, 0.0), 0.0, SkiTexts.of("lift_title"), SkiTexts.of("lift_offer"), lift)


func lift() -> void:
	var player: Player = ground.player()
	player.on_foot()
	player.velocity = Vector3.ZERO
	player.global_position = TerrainShape.shared().on_ground(PisteSlope.middle(2.0) + Vector2(0, 0.5), 0.05)
	(player.get_node("Body") as Node3D).rotation.y = PI
	var rig: Node = player.get_node("CameraRig")
	rig.set("yaw", PI)
	rig.call("snap")


func start(racing: bool) -> AlpineSkiing:
	var player: Player = ground.player()
	if Weather.snow_cover_at(player.global_position.y) < 0.4:
		Season.use(&"winter")
	var skis := AlpineSkiing.new(racing, SkiOutfit.Kind.RACE if racing else SkiOutfit.Kind.JACKET)
	(player.get_node("Body") as Node3D).rotation.y = PI
	player.velocity = Vector3.ZERO
	player.go_by(skis)
	Lesson.start(skis, "piste")
	return skis


## Along both sides of the course, and across before the edge and the jump.
func _blue_lines(ribbon: PisteRibbon) -> void:
	for side: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		for i: int in 105:
			var down: float = 16.0 + i * 4.0
			line.append(PisteSlope.middle(down) + PisteRibbon.side_at(PisteSlope.middle, down) * side * 11.5)
		ribbon.dye(line)
	for down: float in [178.0, 184.0, 296.0, 301.5, PisteSlope.FINISH]:
		var right: Vector2 = PisteRibbon.side_at(PisteSlope.middle, down)
		ribbon.dye(PackedVector2Array([PisteSlope.middle(down) - right * 11.0, PisteSlope.middle(down) + right * 11.0]), 0.28)


## Where one would fly off: outside of the bends and beside the landings.
func _nets() -> void:
	for piece: Array in [[62.0, 150.0, 1.0], [186.0, 290.0, -1.0], [206.0, 262.0, 1.0], [310.0, 420.0, 1.0], [318.0, 372.0, -1.0]]:
		var line := PackedVector2Array()
		var count: int = ceili((piece[1] - piece[0]) / 5.0)
		for i: int in count + 1:
			var down: float = lerpf(piece[0], piece[1], float(i) / count)
			line.append(PisteSlope.middle(down) + PisteRibbon.side_at(PisteSlope.middle, down) * -float(piece[2]) * 18.0)
		add_child(PisteNet.along(line))


func _arch(down: float, word: String) -> void:
	var at: Vector2 = PisteSlope.middle(down)
	var s := MeshSketch.new()
	var top: float = 0.0
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = TerrainShape.shared().on_ground(at + Vector2(side * 9.0, 0))
		top = maxf(top, foot.y + 4.6)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = TerrainShape.shared().on_ground(at + Vector2(side * 9.0, 0))
		s.stick(foot - Vector3(0, 0.6, 0), Vector3(foot.x, top, foot.z), 0.11, 0.09, 8, Color(0.60, 0.58, 0.52, 0.0), true)
	var middle := Vector3(at.x, top - 0.45, at.y)
	s.box(middle, Vector3(18.0, 0.95, 0.10), Color(0.035, 0.15, 0.18, 0.0))
	s.box(middle - Vector3(0, 0.52, 0), Vector3(18.0, 0.08, 0.12), Color(0.62, 0.12, 0.03, 0.0))
	BuildingParts.add_mesh(self, s)
	for turn: float in [0.0, PI]:
		add_child(Station.write(SkiTexts.of(word), middle + Vector3(0, 0, 0.07 if turn == 0.0 else -0.07), turn, 0.010))
