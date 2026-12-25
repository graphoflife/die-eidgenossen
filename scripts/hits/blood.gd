class_name Blood
extends Node3D
## Blood in a fight: a short spray along the cut, drops and stains where it
## falls, on the ground, on clothes and on the blade. Rain and water wash it
## off. One node for a place, made at the first blow that bleeds. The settings
## can switch it off (Options.blood).

## In the air it is bright, or it would look black against the sky.
const IN_AIR := Color(0.56, 0.014, 0.012)
const FRESH := Color(0.27, 0.008, 0.008)
const DRY := Color(0.085, 0.012, 0.010)
## Seconds until a stain has gone dark.
const DRIES: float = 45.0
const SHAPES: int = 4

@export var most_marks: int = 70
## A stain on dry ground is gone after so many seconds; in heavy rain after a small share of that.
@export var lasts: float = 420.0
@export var in_rain: float = 12.0
## Pool under somebody who died: metres across, and seconds to grow.
@export var pool_wide: float = 1.15
@export var pool_seconds: float = 9.0


class Mark:
	var decal: Decal
	var age: float = 0.0
	var washed: float = 0.0
	var wide: float = 0.3
	var grows: float = 0.12
	## Stains on somebody go with them.
	var on_body: bool = false


static var _here: Blood
static var _splats: Array[Texture2D] = []
static var _drop: Mesh
static var _thread: Mesh

var _marks: Array[Mark] = []
var _next: float = 0.0


## After a blow that has met: hit.at and hit.way say where and how.
static func spill(thing: Node, hit: Hit) -> void:
	if not Options.blood or hit.tool in Hit.BLUNT:
		return
	var it: Blood = _in(thing)
	var much: float = clampf(hit.bite(&"flesh"), 0.4, 2.6)
	it._spray(hit, much)
	it._fall_down(hit, much)
	var answers: Object = Hit.answers(thing)
	var figure: Figure = answers as Figure
	if answers is Player:
		figure = (answers as Player).get_node("Body")
	if figure != null:
		it._stain(figure, hit, much)


## Pictures, drops and threads ready before the first blow, deep under the ground.
static func prepare(parent: Node3D, at: Vector3) -> void:
	if not Options.blood:
		return
	var it := Blood.new()
	it.top_level = true
	parent.add_child(it)
	it._spray(Hit.make(&"sword", 1.0, Vector3.FORWARD, at), 0.1)
	for i: int in SHAPES:
		var spot := Decal.new()
		spot.texture_albedo = _splat(i)
		it.add_child(spot)
		spot.global_position = at
	parent.get_tree().create_timer(1.0).timeout.connect(it.queue_free)


## Under somebody who lies there.
static func pool(thing: Node, at: Vector3) -> void:
	if Options.blood:
		var it: Blood = _in(thing)
		it._mark_ground(at + Vector3.UP * 0.4, Vector3.DOWN, it.pool_wide, it.pool_seconds)


## Clean clothes again.
static func wash(figure: Figure) -> void:
	if is_instance_valid(_here):
		for mark: Mark in _here._marks:
			if mark.on_body and is_instance_valid(mark.decal) and figure.is_ancestor_of(mark.decal):
				mark.washed = 1.0


static func _in(thing: Node) -> Blood:
	if not is_instance_valid(_here) or not _here.is_inside_tree():
		_here = Blood.new()
		_here.top_level = true
		var root: Node = thing.get_tree().current_scene
		(root if root != null else thing.get_tree().root).add_child(_here)
	return _here


func _spray(hit: Hit, much: float) -> void:
	var it := CPUParticles3D.new()
	it.one_shot = true
	it.emitting = false
	it.amount = int(10 + 9 * much)
	it.lifetime = 0.38
	it.explosiveness = 0.92
	it.direction = (hit.way + Vector3.UP * 0.35).normalized()
	it.spread = 24.0
	it.initial_velocity_min = 1.0
	it.initial_velocity_max = 2.6 + 1.6 * much
	it.gravity = Vector3(0, -9.8, 0)
	it.scale_amount_min = 0.25
	it.scale_amount_max = 1.5
	it.particle_flag_align_y = true
	var small := Curve.new()
	small.add_point(Vector2(0.0, 1.0))
	small.add_point(Vector2(0.55, 0.9))
	small.add_point(Vector2(1.0, 0.0))
	it.scale_amount_curve = small
	it.mesh = _drop_mesh()
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(it)
	it.global_position = hit.at
	it.emitting = true
	it.finished.connect(it.queue_free)
	_streak(hit, much)


## A thin thread that shoots out along the cut and tears.
func _streak(hit: Hit, much: float) -> void:
	for i: int in 2:
		var it := MeshInstance3D.new()
		it.mesh = _thread_mesh()
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(it)
		var way: Vector3 = (hit.way + Vector3(randf_range(-0.16, 0.16), 0.10 + 0.13 * i, randf_range(-0.16, 0.16))).normalized()
		it.global_transform = Skill.pointing(hit.at, way, Vector3.UP if absf(way.y) < 0.9 else Vector3.FORWARD)
		var long: float = (0.24 + 0.12 * much) * [1.0, 0.6][i]
		it.scale = Vector3(1.0, 0.1, 1.0)
		var move: Tween = it.create_tween().set_parallel()
		move.tween_property(it, "scale", Vector3(1.0, long, 1.0), 0.05)
		move.tween_property(it, "global_position", hit.at + way * long * 2.4 + Vector3.DOWN * 0.06, 0.15).set_ease(Tween.EASE_OUT)
		move.tween_property(it, "scale", Vector3(0.05, long * 0.4, 0.05), 0.09).set_delay(0.06)
		move.chain().tween_callback(it.queue_free)


## Where the drops land: one larger stain and some small ones, further along the cut.
func _fall_down(hit: Hit, much: float) -> void:
	var flat: Vector3 = (hit.way * Vector3(1, 0, 1)).normalized()
	for i: int in int(2 + 2 * much):
		var far: float = 0.25 + 0.5 * i * randf_range(0.6, 1.1)
		var way: Vector3 = (flat.rotated(Vector3.UP, randf_range(-0.35, 0.35)) * far + Vector3.DOWN * 1.3)
		_mark_ground(hit.at, way, randf_range(0.10, 0.22) * (1.6 if i == 0 else 1.0) * lerpf(0.8, 1.4, much / 2.6), 0.12)


func _mark_ground(from: Vector3, way: Vector3, wide: float, grows: float) -> void:
	var query := PhysicsRayQueryParameters3D.create(from, from + way * 2.2)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		query.exclude = [player.get_rid()]
	var seen: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if seen.is_empty():
		return
	var mark: Mark = _new_mark(self, wide, grows)
	mark.decal.size = Vector3(wide, 0.30, wide)
	mark.decal.global_transform = Skill.pointing(seen.position, seen.normal, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU))


## A stain on the clothes; it is thrown on along the cut and moves with the chest.
func _stain(figure: Figure, hit: Hit, much: float) -> void:
	var own: int = 0
	for mark: Mark in _marks:
		if mark.on_body and is_instance_valid(mark.decal) and figure.is_ancestor_of(mark.decal):
			own += 1
	if own >= 5:
		return
	var holder: Node3D = figure.chest()
	var mark: Mark = _new_mark(holder, 0.20 + 0.10 * much, 0.5)
	mark.on_body = true
	mark.decal.size = Vector3(mark.wide, 0.34, mark.wide)
	var middle: Vector3 = holder.global_position
	var at := Vector3(lerpf(middle.x, hit.at.x, 0.3), clampf(hit.at.y, middle.y - 0.22, middle.y + 0.16), lerpf(middle.z, hit.at.z, 0.3))
	at += Vector3(randf_range(-0.07, 0.07), randf_range(-0.10, 0.06), randf_range(-0.07, 0.07))
	mark.decal.global_transform = Skill.pointing(at - hit.way * 0.08, -hit.way, Vector3.UP)


func _new_mark(parent: Node, wide: float, grows: float) -> Mark:
	var mark := Mark.new()
	mark.wide = wide
	mark.grows = grows
	mark.decal = Decal.new()
	mark.decal.texture_albedo = _splat(randi() % SHAPES)
	mark.decal.modulate = FRESH
	mark.decal.upper_fade = 0.02
	mark.decal.lower_fade = 0.02
	mark.decal.normal_fade = 0.25
	mark.decal.distance_fade_enabled = true
	mark.decal.distance_fade_begin = 35.0
	mark.decal.distance_fade_length = 10.0
	parent.add_child(mark.decal)
	_marks.append(mark)
	if _marks.size() > most_marks:
		_remove(0)
	return mark


func _remove(i: int) -> void:
	if is_instance_valid(_marks[i].decal):
		_marks[i].decal.queue_free()
	_marks.remove_at(i)


func _process(delta: float) -> void:
	_next += delta
	var fresh: bool = false
	for mark: Mark in _marks:
		if mark.age < mark.grows + 0.1:
			fresh = true
	if not fresh and _next < 0.5:
		return
	for i: int in range(_marks.size() - 1, -1, -1):
		var mark: Mark = _marks[i]
		if not is_instance_valid(mark.decal):
			_marks.remove_at(i)
			continue
		var at: Vector3 = mark.decal.global_position
		mark.age += _next
		mark.washed += _next * (1.0 / lasts + Weather.rainfall_at(at.y) / in_rain + Weather.snowfall_at(at.y) / 60.0)
		if mark.on_body and TerrainShape.shared().water_level_at(at.x, at.z) > at.y:
			mark.washed += _next * 0.8
		if mark.washed >= 1.0 or not Options.blood:
			_remove(i)
			continue
		var grown: float = lerpf(0.35, 1.0, sqrt(clampf(mark.age / mark.grows, 0.0, 1.0)))
		mark.decal.size = Vector3(mark.wide * grown, mark.decal.size.y, mark.wide * grown)
		mark.decal.modulate = Color(FRESH.lerp(DRY, smoothstep(0.0, DRIES, mark.age)), 1.0 - smoothstep(0.55, 1.0, mark.washed))
	_next = 0.0


## Laid over a blade; albedo_color.a says how much.
static func on_iron() -> StandardMaterial3D:
	var it := StandardMaterial3D.new()
	it.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	it.albedo_texture = _splat(0)
	it.uv1_triplanar = true
	it.uv1_scale = Vector3(7.0, 2.2, 7.0)
	it.roughness = 0.35
	return it


static func _drop_mesh() -> Mesh:
	if _drop == null:
		var ball := SphereMesh.new()
		ball.radius = 0.0048
		ball.height = 0.024
		ball.radial_segments = 8
		ball.rings = 4
		ball.material = _wet()
		_drop = ball
	return _drop


## One metre long, thin at both ends.
static func _thread_mesh() -> Mesh:
	if _thread == null:
		var it := SphereMesh.new()
		it.radius = 0.0055
		it.height = 1.0
		it.radial_segments = 6
		it.rings = 8
		it.material = _wet()
		_thread = it
	return _thread


## Red also in the shade: a little light of its own.
static func _wet() -> StandardMaterial3D:
	var it := StandardMaterial3D.new()
	it.albedo_color = IN_AIR
	it.roughness = 0.75
	it.metallic_specular = 0.15
	it.emission_enabled = true
	it.emission = Color(0.20, 0.003, 0.002)
	return it


## A stain with lobes and a few drops around it.
static func _splat(which: int) -> Texture2D:
	if _splats.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 1386
		for i: int in SHAPES:
			_splats.append(_paint(rng))
	return _splats[which]


static func _paint(rng: RandomNumberGenerator) -> Texture2D:
	const SIDE: int = 96
	var balls: Array[Vector3] = [Vector3(0, 0, 0.42)]
	for i: int in 7:
		var a: float = rng.randf() * TAU
		balls.append(Vector3(cos(a), sin(a), 0) * rng.randf_range(0.25, 0.48) + Vector3(0, 0, rng.randf_range(0.10, 0.24)))
	for i: int in 9:
		var a: float = rng.randf() * TAU
		balls.append(Vector3(cos(a), sin(a), 0) * rng.randf_range(0.62, 0.90) + Vector3(0, 0, rng.randf_range(0.025, 0.07)))
	var image := Image.create(SIDE, SIDE, true, Image.FORMAT_RGBA8)
	for y: int in SIDE:
		for x: int in SIDE:
			var p := Vector2(x + 0.5, y + 0.5) / SIDE * 2.0 - Vector2.ONE
			var sum: float = 0.0
			for ball: Vector3 in balls:
				sum += pow(ball.z / maxf(p.distance_to(Vector2(ball.x, ball.y)), 0.001), 4.0)
			var alpha: float = smoothstep(0.75, 1.25, sum) * (1.0 - smoothstep(0.92, 1.0, p.length()))
			image.set_pixel(x, y, Color(1, 1, 1, alpha * 0.92))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
