extends LabLane
## The bow: discs at 10, 20 and 40 metres, one that moves, and things on cords.

## From the line on the floor.
const FAR: Array[float] = [10.0, 20.0, 40.0]
const LINE: float = -2.4
## Points for the middle.
const BEST: int = 4

var _shots: int = 0
var _points: int = 0


func _init() -> void:
	id = &"bow"
	title = "Bow"
	title_de = "Bogen"
	card = &"bow"


func furnish() -> void:
	add_child(LabParts.slab(Vector3(0, 0.0, LINE), Vector3(14.0, 0.04, 0.10), LabParts.ACCENT))
	for i: int in FAR.size():
		var at := Vector3(-5.6 + i * 3.0, 0, LINE - FAR[i])
		LabParts.box(self, at + Vector3(0, 0, -0.35), Vector3(1.7, 2.3, 0.25))
		LabParts.floor_words(self, "%d m" % int(FAR[i]), at + Vector3(0, 0, 1.1), 0.5)
	# The rail of the one that moves, and the beam for the things on cords.
	for post: Array in [[Vector3(4.6, 0, LINE - 25.0), 2.4, 2.4], [Vector3(4.6, 0, LINE - 12.0), 3.0, 2.2]]:
		for side: float in [-1.0, 1.0]:
			LabParts.box(self, (post[0] as Vector3) + Vector3(side * post[2], 0, 0), Vector3(0.14, post[1], 0.14))
		LabParts.box(self, (post[0] as Vector3) + Vector3(0, post[1], 0), Vector3(post[2] * 2.0 + 0.14, 0.14, 0.14))


func put_up_loose(to: Node3D) -> void:
	for i: int in FAR.size():
		_disc(to, Vector3(-5.6 + i * 3.0, 1.35, LINE - FAR[i]), 0.0)
	_disc(to, Vector3(4.6, 1.35, LINE - 25.0), 1.6)
	for i: int in 4:
		var thing := HangingTarget.new()
		thing.kind = [HangingTarget.Kind.JUG, HangingTarget.Kind.SACK, HangingTarget.Kind.BELL, HangingTarget.Kind.JUG][i]
		thing.cord = [0.7, 0.5, 0.6, 1.0][i]
		thing.position = Vector3(3.1 + i * 1.0, 2.98, LINE - 12.0)
		to.add_child(thing)


func _disc(to: Node3D, at: Vector3, swing: float) -> void:
	var disc := TargetDisc.new()
	disc.position = at
	disc.swing = swing
	disc.hit_ring.connect(func(points: int) -> void:
		_shots += 1
		_points += points
		_show_points(to, at, points))
	to.add_child(disc)


## The points rise above the disc, larger the further away it is.
func _show_points(to: Node3D, at: Vector3, points: int) -> void:
	var label := Label3D.new()
	label.text = str(points)
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = 0.004 * clampf(at.distance_to(Vector3(0, 0, LINE)) / 10.0, 1.0, 4.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = LabParts.ACCENT if points == BEST else LabParts.GREY.darkened(0.45)
	label.position = at + Vector3(0, 1.15, 0.3)
	to.add_child(label)
	var rises: Tween = label.create_tween()
	rises.tween_property(label, ^"position:y", at.y + 1.7, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	rises.parallel().tween_property(label, ^"modulate:a", 0.0, 0.4).set_delay(0.7)
	rises.tween_callback(label.queue_free)
	if points == BEST:
		SkillSounds.play(self, &"chapel_bell", player().global_position + Vector3.UP * 1.6, -8.0, 2.0)


func versions() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for way: StringName in BowWay.ALL:
		all.append({id = way, title = BowWay.get_way(way).title})
	return all


func chosen() -> StringName:
	return Options.bow_way


func choose_version(version: StringName) -> void:
	BowWay.choose(version)
	# The bow in the hand learns the new way when it is taken up again.
	player().gear.sheathe()
	arrive(player())


func arrive(who: Player) -> void:
	who.gear.choose(&"bow")
	if not who.gear.drawn:
		who.gear.draw()


func leave(who: Player) -> void:
	who.gear.sheathe()


func put_back() -> void:
	super()
	_shots = 0
	_points = 0


func numbers() -> Array:
	return [["hits", str(_shots)], ["points", str(_points)]]
