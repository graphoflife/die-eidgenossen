class_name WaterReading
extends Node3D
## Fish that stand somewhere in the water before the angler, and the signs that
## betray them: rings, bubbles, small fish that skip away, a shadow. The nearer
## the float lands, the surer that very fish comes. Landing on its head scares it.

class Lie:
	var at := Vector3.ZERO
	var kind: FishKind
	var kilos: float = 0.5
	## Seconds until it moves on, and until it shows itself again.
	var stays: float = 60.0
	var shows_in: float = 2.0
	var shadow: FishModel
	var seed_time: float = 0.0


## How many fish show themselves at the same time.
@export var most: int = 5
@export var nearest: float = 4.0
@export var furthest: float = 10.0
## A float this near is seen; nearer than SCARED it frightens.
@export var sees: float = 1.9
@export var scared: float = 0.35
@export var legend_chance: float = 0.035

## Up to this width, metres, running water has the fish of a brook.
const BROOK_WIDEST: float = 15.0
## A cast that lands so near the bank still counts as in the river.
const BANK: float = 2.0

var lies: Array[Lie] = []
var water: Vector3

var _marks := WaterMarks.new()
var _bubbles := MultiMeshInstance3D.new()
var _bubble_age := PackedFloat32Array()
var _next_bubble: int = 0
var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _from := Vector3.ZERO
var _again: float = 0.0


func _ready() -> void:
	_rng.randomize()
	top_level = true
	add_child(_marks)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 0.6
	ball.radial_segments = 8
	ball.rings = 4
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.85, 0.95, 0.95, 0.42)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.1
	clear.render_priority = 2
	ball.material = clear
	_bubbles.multimesh = MultiMesh.new()
	_bubbles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_bubbles.multimesh.mesh = ball
	_bubbles.multimesh.instance_count = 24
	_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bubbles)
	for i: int in 24:
		_bubble_age.append(9.0)
		_bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## Lake or pond, river, brook: which fish can be here at all?
static func water_at(at: Vector3) -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	if shape is LucerneShape:
		return Vector3(1, 0, 0) if at.x > -90.0 else Vector3(0, 1, 0)
	if shape is TrueShape and not shape.is_still_water(at.x, at.z):
		var river: Vector4 = (shape as TrueShape).shores.river_at(at.x, at.z)
		if river.x < BANK:
			return Vector3(0, 1, 0) if river.w * 2.0 > BROOK_WIDEST else Vector3(0, 0, 1)
	return Vector3(1, 0, 0)


func look(delta: float, from: Vector3, ahead: Vector3) -> void:
	_from = from
	_again -= delta
	if lies.size() < most and _again <= 0.0:
		_again = 0.7 if not lies.is_empty() else 0.05
		_settle(ahead)
	for lie: Lie in lies.duplicate():
		lie.stays -= delta
		lie.shows_in -= delta
		if lie.shadow != null:
			_swim(lie, delta)
		if lie.stays < 0.0 or lie.at.distance_to(from) > furthest * 1.6:
			drop(lie)
		elif lie.shows_in < 0.0:
			_show(lie)
	_marks.live(delta)
	_rise_bubbles(delta)


func drop(lie: Lie) -> void:
	lies.erase(lie)
	if lie.shadow != null:
		lie.shadow.queue_free()


func _settle(ahead: Vector3) -> void:
	var way: Vector3 = ahead.rotated(Vector3.UP, _rng.randf_range(-1.15, 1.15)) * _rng.randf_range(nearest, furthest)
	var at: Vector3 = _from + way
	var depth: float = _shape.water_depth_at(at.x, at.z)
	if depth < 0.35:
		return
	for other: Lie in lies:
		if other.at.distance_to(at) < 2.2:
			return
	at.y = _shape.water_level_at(at.x, at.z)
	var lie := Lie.new()
	lie.at = at
	lie.kind = draw_kind(at, -1)
	lie.kilos = draw_kilos(lie.kind)
	lie.stays = _rng.randf_range(35.0, 80.0)
	lie.shows_in = _rng.randf_range(0.3, 3.0)
	lie.seed_time = _rng.randf() * 100.0
	if lie.kind.shows == FishKind.Sign.SHADOW or lie.kilos >= lie.kind.legend * 0.85 and lie.kind.legend > 3.0:
		lie.shadow = FishModel.new(lie.kind, lie.kilos)
		lie.shadow.shade()
		lie.shadow.alive = 0.0
		add_child(lie.shadow)
		_swim(lie, 0.0)
	lies.append(lie)


## bait -1 = any. Kinds that like water, hour, weather and bait come more often.
func draw_kind(at: Vector3, bait: int) -> FishKind:
	water = water_at(at)
	var dark: float = clampf(Weather.wetness + Weather.rainfall_at(at.y), 0.0, 1.0)
	var shares := PackedFloat32Array()
	for kind: FishKind in FishKind.all():
		var share: float = kind.waters.dot(water) * (0.05 + kind.appetite(DayClock.april_hour(), dark))
		shares.append(share * (kind.baits[bait] + 0.02 if bait >= 0 else 1.0))
	return FishKind.all()[_rng.rand_weighted(shares)]


func draw_kilos(kind: FishKind) -> float:
	if _rng.randf() < legend_chance:
		return kind.legend * _rng.randf_range(0.86, 1.0)
	return lerpf(kind.least, kind.most, pow(_rng.randf(), 2.0))


## The fish that notices a float here, or null.
func noticed(at: Vector3) -> Lie:
	var best: Lie = null
	var least: float = sees
	for lie: Lie in lies:
		var far: float = Vector2(lie.at.x - at.x, lie.at.z - at.z).length()
		if far < least:
			least = far
			best = lie
	return best


## A float that falls on its head: it is gone, with a swirl.
func startle(at: Vector3) -> bool:
	var lie: Lie = noticed(at)
	if lie == null or Vector2(lie.at.x - at.x, lie.at.z - at.z).length() > scared:
		return false
	_marks.ring(lie.at, 1.3, 1.3)
	WaterRipples.touch(lie.at, 0.35, -0.03)
	drop(lie)
	return true


func ring(at: Vector3, radius: float, strength: float) -> void:
	_marks.ring(at, radius, strength)


func _show(lie: Lie) -> void:
	match lie.kind.shows:
		FishKind.Sign.RINGS:
			lie.shows_in = _rng.randf_range(3.5, 8.0)
			_marks.ring(lie.at, _rng.randf_range(0.8, 1.05) + 0.25 * minf(lie.kilos, 3.0), 2.0, 3.4)
			WaterRipples.touch(lie.at, 0.14, 0.022)
			SkillSounds.play(self, &"life_plop", lie.at, -12.0, _rng.randf_range(1.0, 1.5))
		FishKind.Sign.BUBBLES:
			# A string of small bubbles, then a pause.
			lie.shows_in = _rng.randf_range(0.18, 0.5) if _rng.randf() < 0.82 else _rng.randf_range(2.0, 4.5)
			lie.at += Vector3(_rng.randf_range(-0.05, 0.05), 0, _rng.randf_range(-0.05, 0.05))
			_bubble(lie.at + Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12)))
		FishKind.Sign.FRY:
			lie.shows_in = _rng.randf_range(4.0, 9.0)
			_skip(lie)
		FishKind.Sign.SHADOW:
			lie.shows_in = _rng.randf_range(9.0, 16.0)
			_marks.ring(lie.at, 1.3, 1.0, 3.4)


## Small fish leap away from the hunter, one after the other.
func _skip(lie: Lie) -> void:
	var way := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	for i: int in 5:
		var at: Vector3 = lie.at + way * (0.12 + 0.17 * i) + Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12))
		get_tree().create_timer(0.07 * i + _rng.randf() * 0.05).timeout.connect(func() -> void:
			_marks.ring(at, 0.32, 2.0, 1.4)
			_bubble(at + Vector3.UP * 0.03)
			if i % 2 == 0:
				SkillSounds.play(self, &"drip", at, -9.0, 1.4))


func _swim(lie: Lie, _delta: float) -> void:
	lie.seed_time += _delta
	var t: float = lie.seed_time * 0.22
	var off := Vector3(sin(t), 0, 0.55 * sin(t * 1.7 + 1.0)) * 0.55
	var way := Vector3(cos(t), 0, 0.55 * 1.7 * cos(t * 1.7 + 1.0))
	var bed: float = _shape.height_at(lie.at.x, lie.at.z)
	lie.shadow.global_position = lie.at + off + Vector3.DOWN * minf(0.24, (lie.at.y - bed) * 0.6)
	lie.shadow.global_rotation = Vector3(0, atan2(-way.x, -way.z), 0)


func _bubble(at: Vector3) -> void:
	_next_bubble = (_next_bubble + 1) % _bubble_age.size()
	_bubble_age[_next_bubble] = 0.0
	_bubbles.multimesh.set_instance_transform(_next_bubble, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.035, 0.075)), at))


func _rise_bubbles(delta: float) -> void:
	for i: int in _bubble_age.size():
		if _bubble_age[i] > 2.0:
			continue
		_bubble_age[i] += delta
		if _bubble_age[i] > 1.1:
			_bubble_age[i] = 9.0
			var at: Vector3 = _bubbles.multimesh.get_instance_transform(i).origin
			_marks.ring(at, 0.22, 1.5, 1.2)
			_bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), at))


## See ComesAlong. Another water or none: it is read anew.
func land_changed(_by: Vector3) -> void:
	_shape = Journey.stream.land_now()
