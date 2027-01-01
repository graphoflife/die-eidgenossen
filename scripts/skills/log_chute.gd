class_name LogChute
extends Node3D
## A trough of logs down a slope. What is pushed in at the top shoots down by
## its own weight, runs out below and is laid on the pile. Better nobody stands
## in it.

signal arrived(piece: LogPiece)

const GROUP: StringName = &"log_chutes"
const WOOD_ON_WOOD: float = 0.17
const WOOD_ON_EARTH: float = 0.48
const PART: float = 4.0
const GRAVITY: float = 9.81
const RUN_OUT: float = 16.0

var speed: float = 0.0
var sliding: LogPiece
var pile: Array[LogPiece] = []

var _corners: Array[Vector2]
var _line := Curve3D.new()
var _trough_long: float = 0.0
var _at: float = 0.0
var _shape: TerrainShape = TerrainShape.shared()
var _rumble: float = 0.0
var _caught: bool = false
var _pile_at: Transform3D


## corners: from the mouth to the lower end, on the map. pile_at = where the
## finished logs lie.
func _init(corners: Array[Vector2], pile_at: Vector2) -> void:
	_corners = corners
	add_to_group(GROUP)
	var last: Vector2 = (corners[-1] - corners[-2]).normalized()
	_pile_at = Transform3D(Basis(Vector3.UP, atan2(last.x, last.y)), _shape.on_ground(pile_at))


func _ready() -> void:
	_line.bake_interval = 0.4
	var last: float = mouth_height()
	for i: int in _corners.size() - 1:
		var steps: int = ceili(_corners[i].distance_to(_corners[i + 1]) / 2.0)
		for k: int in steps + (1 if i == _corners.size() - 2 else 0):
			var at: Vector2 = _corners[i].lerp(_corners[i + 1], float(k) / steps)
			# Never uphill, never in the ground.
			var high: float = minf(maxf(_shape.height_at(at.x, at.y) + 0.24, last - 1.6), last - 0.03)
			high = maxf(high, _shape.height_at(at.x, at.y) + 0.12)
			_line.add_point(Vector3(at.x, high, at.y))
			last = high
	_trough_long = _line.get_baked_length()
	var way: Vector2 = (_corners[-1] - _corners[-2]).normalized()
	for k: int in 8:
		var at: Vector2 = _corners[-1] + way * RUN_OUT * (k + 1.0) / 8.0
		_line.add_point(_shape.on_ground(at, 0.0))
	_build()


func mouth_height() -> float:
	return _shape.height_at(_corners[0].x, _corners[0].y) + 0.22


func mouth() -> Vector3:
	return _line.sample_baked(0.0)


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	var from: float = 0.0
	while from < _trough_long - 0.5:
		var to: float = minf(from + PART, _trough_long)
		var a: Vector3 = _line.sample_baked(from)
		var b: Vector3 = _line.sample_baked(to)
		var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(b - a).normalized()
		var wide: float = 1.0 + 0.35 * smoothstep(5.0, 0.0, from)
		for piece: Array in [[-0.17, 0.0, 0.125], [0.17, 0.0, 0.125], [-0.47, 0.17, 0.135], [0.47, 0.17, 0.135]]:
			var off: Vector3 = side * float(piece[0]) * wide + up * (float(piece[1]) - 0.10)
			var thick: float = float(piece[2]) * rng.randf_range(0.9, 1.08)
			sketch.cut_log(a + off - (b - a).normalized() * 0.12, b + off * Vector3(1, 1, 1) + (b - a).normalized() * 0.10, thick, BuildingParts.shade(BuildingParts.OLD_LOG, rng, 0.2), BuildingParts.CUT_WOOD, 8)
		# Sleepers and posts carry it where the ground falls away.
		var low: float = _shape.height_at(a.x, a.z)
		sketch.cut_log(a + side * 0.85 - up * 0.27, a - side * 0.85 - up * 0.27, 0.085, BuildingParts.shade(BuildingParts.OLD_LOG, rng, 0.2), BuildingParts.CUT_WOOD, 7)
		for hand: float in [-1.0, 1.0]:
			var post: Vector3 = a + side * hand * 0.72
			sketch.stick(Vector3(post.x, low - 0.3, post.z), post + Vector3.UP * 0.36, 0.055, 0.045, 6, BuildingParts.OLD_LOG)
		var turn: Basis = Basis(side, up, side.cross(up))
		for hand: float in [-0.5, 0.5]:
			BuildingParts.add_box(body, (a + b) * 0.5 + side * hand * wide + up * 0.06, Vector3(0.24, 0.46, a.distance_to(b)), turn)
		BuildingParts.add_box(body, (a + b) * 0.5 - up * 0.10, Vector3(0.9, 0.22, a.distance_to(b)), turn)
		from = to
	BuildingParts.add_mesh(self, sketch)
	# Two bars under the pile keep it off the wet ground.
	var bars := MeshSketch.new()
	for z: float in [-1.2, 1.2]:
		bars.cut_log(Vector3(-0.4, 0.08, z), Vector3(4.4, 0.08, z), 0.10, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 8)
	var under: MeshInstance3D = BuildingParts.add_mesh(self, bars)
	under.transform = _pile_at


func is_free() -> bool:
	return sliding == null


func launch(piece: LogPiece) -> void:
	sliding = piece
	piece.set_moving(true)
	_at = 0.6
	speed = 1.4
	_caught = false
	_rumble = 0.0


func _physics_process(delta: float) -> void:
	if sliding == null:
		return
	var wood: bool = _at < _trough_long
	var ahead: Vector3 = _line.sample_baked(_at)
	var behind: Vector3 = _line.sample_baked(maxf(_at - sliding.length, 0.0))
	if _at < sliding.length:
		# The tail still lies on the edge of the clearing.
		var out: Vector3 = (_line.sample_baked(0.0) - _line.sample_baked(1.0)).normalized()
		behind = _line.sample_baked(0.0) + Vector3(out.x, 0, out.z) * (sliding.length - _at)
		behind.y = maxf(_shape.height_at(behind.x, behind.z) + 0.1, behind.y)
	var down: float = (behind.y - ahead.y) / maxf(sliding.length, 1.0)
	var pull: float = GRAVITY * (down - (WOOD_ON_WOOD if wood else WOOD_ON_EARTH) * sqrt(maxf(1.0 - down * down, 0.0)))
	speed = maxf(speed + (pull - 0.012 * speed * speed) * delta, 0.9 if wood else 0.0)
	_at += speed * delta
	var up: Vector3 = Vector3.UP * (sliding.thick + 0.03)
	sliding.lay(ahead + up, behind + up)
	_rumble -= speed * delta
	if _rumble <= 0.0:
		_rumble = 2.2
		SkillSounds.play(self, &"tools/scrape", ahead, clampf(speed * 1.6 - 6.0, -6.0, 12.0), 0.7 + speed * 0.05, 0.9)
		if randf() < 0.6:
			SkillSounds.play(self, &"tools/log_lands", ahead, 3.0, randf_range(0.85, 1.1))
		if not wood:
			WoodChips.burst(self, ahead, Vector3.UP, WoodChips.Shape.DUST, Color(0.36, 0.30, 0.20, 0.5), 8, 2.5, 1.5, 80.0, 1.3)
	_watch(ahead, behind)
	if speed <= 0.02 or _at >= _line.get_baked_length() - 0.1:
		_to_pile()


func _watch(ahead: Vector3, behind: Vector3) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or _caught or speed < 1.5:
		return
	var at: Vector3 = player.global_position
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(at + Vector3.UP * 0.3, ahead, behind)
	var off := Vector3(at.x - near.x, 0, at.z - near.z)
	if off.length() > 0.75 or absf(near.y - at.y) > 1.2:
		return
	_caught = true
	var side: Vector3 = (ahead - behind).cross(Vector3.UP).normalized()
	side *= 1.0 if off.dot(side) >= 0.0 else -1.0
	var safe: Vector3 = near + side * 1.5
	player.moves.stop()
	player.global_position = _shape.on_ground(Vector2(safe.x, safe.z), 0.05)
	player.stagger(1.0, side * 2.5)
	(player.get_node("Survival") as Survival).spend(0.6)
	Faint.fall(self, 1.4)
	Lines.say("haul_hit", 4.0)


## Rolled beside the others: four in a row, then the next row on top.
func _to_pile() -> void:
	var piece: LogPiece = sliding
	sliding = null
	speed = 0.0
	var number: int = pile.size()
	pile.append(piece)
	@warning_ignore("integer_division")
	var row: int = number / 4
	var slot := Vector3(0.45 + (number % 4) * 0.72 + 0.36 * (row % 2), 0.18 + piece.thick + row * 0.50, 0.0)
	var from: Transform3D = piece.global_transform
	var butt: Vector3 = _pile_at * (slot + Vector3(0, 0, piece.length * 0.5))
	var end: Vector3 = _pile_at * (slot - Vector3(0, (piece.thick - piece.thin) * 0.8, piece.length * 0.5))
	var goal: Transform3D = LogPiece.frame(butt, end)
	var roll: Tween = create_tween()
	roll.tween_method(func(t: float) -> void:
		piece.global_transform = from.interpolate_with(goal, t).translated(Vector3.UP * sin(t * PI) * 0.25), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	roll.tween_callback(func() -> void:
		piece.set_moving(false)
		SkillSounds.play(self, &"tools/log_lands", piece.global_position, 6.0, 0.85)
		arrived.emit(piece))
