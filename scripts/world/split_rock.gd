class_name SplitRock
extends WorkRock
## A boulder that blocks the way. One of its cracks goes through, the others
## are only skin. Three holes along the true crack, three wedges, driven in
## evenly, and it falls apart. Loose stones lie on top of it.

signal split

enum State {CRACK, HOLES, WEDGES, SPLITTING, OPEN}

## A good blow opens a hole or drives a wedge by so much.
@export var hole_bite: float = 0.36
@export var wedge_bite: float = 0.25
## A wedge that runs so far ahead of the others jumps out.
@export var wedge_ahead: float = 0.55
@export var gives_way: float = 0.95

## Where the holes sit along the crack: 0 = level in front, PI / 2 = on top.
const HOLES: Array[float] = [0.18, 0.62, 1.05]

var state: State = State.CRACK
var wedges: Array[Node3D] = []

var _halves: Array[StaticBody3D] = []
## Radius of the three holes.
var _holes: Array[float] = [0.0, 0.0, 0.0]
var _loose: Array[Node3D] = []


func _ready() -> void:
	var marks := RockMarks.new()
	var through: Array[Vector3] = []
	for i: int in 25:
		var turn: float = lerpf(-0.75, 2.0, i / 24.0)
		through.append(Vector3(_wander(turn), sin(turn), cos(turn)))
	marks.add(along(through), RockMarks.Kind.THROUGH)
	for turn: float in HOLES:
		spot_at(Vector3(_wander(turn), sin(turn), cos(turn)), 1.0)
	# Two that promise more than they hold; they cross the layers.
	for side: float in [-1.0, 1.0]:
		var skin_deep: Array[Vector3] = []
		for i: int in 13:
			var share: float = i / 12.0
			skin_deep.append(Vector3(side * (0.52 + 0.45 * share), 0.80 - 1.05 * share + 0.08 * sin(i * 1.9), 1.0))
		marks.add(along(skin_deep), RockMarks.Kind.SKIN)
		spot_at(skin_deep[4], 0.0)
		spot_at(skin_deep[8], 0.0)
	wear(marks)
	for side: float in [-1.0, 1.0]:
		var outside: ArrayMesh = half_mesh(side, false)
		var body: StaticBody3D = solid(outside)
		body.add_child(draw_skin(outside))
		body.add_child(draw(half_mesh(side, true), true))
		add_child(body)
		_halves.append(body)
	_lay_loose_stones()
	recall_work()


func _lay_loose_stones() -> void:
	for side: float in [-1.0, 1.0]:
		var stone := Node3D.new()
		stone.add_child(draw(RockShapes.mesh(RockShapes.Kind.BLOCK, 1, 1), false, 0.4 + side * 0.2))
		stone.scale = Vector3.ONE * 0.21
		stone.rotation = Vector3(0.2, side * 1.3, 0.1)
		stone.position = skin(Vector3(side * 0.42, 1.0, 0.35)) + Vector3.UP * 0.11
		add_child(stone)
		_loose.append(stone)


func tool() -> StringName:
	return &"hammer" if state == State.WEDGES else &"pick"


func strike(spot: Spot, force: float, good: bool) -> StringName:
	var at: Vector3 = to_global(spot.at)
	match state:
		State.CRACK:
			if spot.worth < 0.5:
				_shake()
				return &"bad"
			if not good:
				return &"light"
			spot.depth = minf(spot.depth + hole_bite * force, 1.0)
			_holes[spots.find(spot)] = 0.03 + 0.055 * spot.depth
			_draw_holes()
			if _least() >= 1.0:
				state = State.HOLES
				Lines.say("rock_wedges", 5.0)
			return &"good"
		State.WEDGES:
			var number: int = spots.find(spot)
			if not good:
				return &"light"
			spot.depth = minf(spot.depth + wedge_bite * force, 1.0)
			SkillSounds.play(self, &"anvil", at, 0.0, 1.0 + 0.7 * spot.depth)
			if spot.depth - _least() > wedge_ahead:
				# Driven alone it finds no hold.
				spot.depth = 0.0
				_jump_out(wedges[number])
				Lines.say("rock_even", 4.0)
				return &"bad"
			_seat(number)
			if _least() >= 1.0:
				_split()
			elif _least() > 0.7:
				SkillSounds.play(self, &"creak", global_position, -2.0, 0.6)
			return &"good"
	return &"light"


func _least() -> float:
	return minf(minf(spots[0].depth, spots[1].depth), spots[2].depth)


func knock(spot: Spot) -> float:
	return 0.75 if spot.worth > 0.5 else 0.0


func offer() -> String:
	return "Set the wedges" if state == State.HOLES else ""


func use_hands() -> void:
	if state != State.HOLES:
		return
	_set_wedges()
	SkillSounds.play(self, &"anvil", to_global(spots[1].at), -8.0, 1.6)
	Lines.say("rock_evenly", 5.0)


func _set_wedges() -> void:
	state = State.WEDGES
	for i: int in 3:
		spots[i].depth = 0.0
		var wedge: Node3D = CraftTools.wedge()
		add_child(wedge)
		wedges.append(wedge)
		_seat(i)
	for i: int in range(3, spots.size()):
		spots[i].open = false


func _seat(number: int) -> void:
	var spot: Spot = spots[number]
	var proud: float = lerpf(0.10, 0.015, spot.depth)
	wedges[number].transform = Skill.pointing(spot.at + spot.out * proud, spot.out, Vector3.RIGHT)


func _jump_out(wedge: Node3D) -> void:
	var back: Transform3D = wedge.transform
	var hop: Tween = create_tween()
	hop.tween_property(wedge, "position", back.origin + Vector3(randf_range(-0.2, 0.2), 0.45, 0.5), 0.18)
	hop.tween_property(wedge, "position", back.origin + back.basis.y * 0.08, 0.35)


func _draw_holes() -> void:
	var holes: Array[Vector4] = []
	for i: int in 3:
		var at: Vector3 = spots[i].at
		holes.append(Vector4(at.x, at.y, at.z, _holes[i]))
	look.set_shader_parameter(&"holes", holes)


# --- Danger ---------------------------------------------------------------------------

## A wrong blow shakes the whole rock, and what lies on it.
func _shake() -> void:
	if _loose.is_empty():
		return
	var stone: Node3D = _loose.pop_back()
	SkillSounds.play(self, &"step_gravel", stone.global_position, 4.0, 1.2)
	WoodChips.burst(self, stone.global_position, Vector3(0, -0.4, 1), WoodChips.Shape.GRIT, Color(0.45, 0.42, 0.36), 10, 1.0, 1.6, 40.0)
	Lines.say("rock_loose", 2.5)
	var start: Vector3 = stone.position
	var lip := Vector3(start.x, start.y - 0.05, half.z + 0.12)
	var ground: Vector3 = _landing_of(stone)
	var fall: Tween = create_tween()
	fall.tween_property(stone, "rotation:x", 0.5, 0.75)
	fall.tween_property(stone, "position", lip, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.parallel().tween_property(stone, "rotation:x", 2.6, 0.35)
	fall.tween_property(stone, "position", ground, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.parallel().tween_property(stone, "rotation:x", 5.0, 0.42)
	fall.tween_callback(func() -> void:
		SkillSounds.play(self, &"land_stone", to_global(ground), 8.0, 0.8)
		WoodChips.burst(self, to_global(ground), Vector3.UP, WoodChips.Shape.DUST, Color(0.42, 0.38, 0.30, 0.5), 8, 1.4, 1.2, 80.0)
		if bump(to_global(ground), 0.65, global_basis.z * 2.5, 0.4):
			Lines.say("rock_toes", 4.0))
	fall.tween_property(stone, "position", ground + _rolls_on(start.x), 0.5).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(stone, "rotation:x", 6.4, 0.5)


## Where a loose stone hits the ground, and how far it rolls from there.
func _landing_of(stone: Node3D) -> Vector3:
	var x: float = stone.position.x * 0.9
	return Vector3(x, _floor_at(Vector3(x, 0, half.z + 0.62)) + 0.12, half.z + 0.62)


static func _rolls_on(side: float) -> Vector3:
	return Vector3(signf(side) * 0.55, 0, 0.35)


func _floor_at(local: Vector3) -> float:
	var at: Vector3 = to_global(local)
	return TerrainShape.shared().height_at(at.x, at.z) - global_position.y


func _split() -> void:
	state = State.SPLITTING
	for spot: Spot in spots:
		spot.open = false
	Lines.say("rock_cracks", 2.4)
	for i: int in 4:
		get_tree().create_timer(i * 0.24).timeout.connect(func() -> void: SkillSounds.play(self, &"creak", global_position, 2.0, 0.55 + i * 0.12))
	get_tree().create_timer(gives_way).timeout.connect(_fall_apart)


func _lies_open(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, -side * 0.20), Vector3(side * half.x * 0.58, -0.10, 0.0))


# --- Coming back to it ----------------------------------------------------------------

func _to_memory() -> Dictionary:
	return {state = State.OPEN if state == State.SPLITTING else state, loose = _loose.size(), holes = _holes.duplicate(),
			depths = spots.map(func(it: Spot) -> float: return it.depth)}


func _recall(data: Dictionary) -> void:
	while _loose.size() > int(data.loose):
		var stone: Node3D = _loose.pop_back()
		stone.position = _landing_of(stone) + _rolls_on(stone.position.x)
		stone.rotation.x = 6.4
	_holes.assign(data.holes)
	_draw_holes()
	if data.state == State.WEDGES:
		_set_wedges()
	state = data.state
	for i: int in spots.size():
		spots[i].depth = data.depths[i]
	if state == State.WEDGES:
		for i: int in 3:
			_seat(i)
	elif state == State.OPEN:
		for spot: Spot in spots:
			spot.open = false
		look.set_shader_parameter(&"through_width", 0.0)
		for i: int in 2:
			_halves[i].transform = _lies_open(-1.0 if i == 0 else 1.0)


func _fall_apart() -> void:
	SkillSounds.play(self, &"thunder_near", global_position, -4.0, 1.5, 2.5)
	SkillSounds.play(self, &"land_stone", global_position, 12.0, 0.5)
	look.set_shader_parameter(&"through_width", 0.0)
	for i: int in 3:
		wedges[i].hide()
	WoodChips.burst(self, global_position + Vector3.UP * 0.6, Vector3.UP, WoodChips.Shape.DUST, Color(0.50, 0.46, 0.38, 0.6), 40, 2.6, 2.6, 85.0, 2.0)
	WoodChips.burst(self, global_position + Vector3.UP, Vector3.UP, WoodChips.Shape.GRIT, Color(0.55, 0.52, 0.46), 40, 4.0, 1.6, 70.0, 1.6)
	bump(to_global(Vector3(0, 0, half.z + 0.4)), 1.3, global_basis.z * 3.2, 0.12)
	while not _loose.is_empty():
		_shake()
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var goal: Transform3D = _lies_open(side)
		var roll: Tween = create_tween()
		roll.tween_property(_halves[i], "transform", goal, 0.75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		roll.tween_property(_halves[i], "transform", goal * Transform3D(Basis(Vector3.BACK, side * 0.05), Vector3.ZERO), 0.22)
		roll.tween_property(_halves[i], "transform", goal, 0.18)
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		state = State.OPEN
		Lines.say("rock_open", 5.0)
		split.emit())
