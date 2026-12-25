extends Node3D
## Landing stages with their waiting halls, one steamer moored and one under way
## on a wide round over the lake. That such ships ran in 1950 is documented, where
## the stages lay is a guess.

## Metres along the promenade: the openings of the railing in quay_ground.gd.
@export var stages: Array[float] = [170.0, 560.0]
@export var stage_out: float = 12.0
@export var ship_speed: float = 4.6
## The round of the second ship: middle, and how far it goes to each side.
@export var round_middle := Vector2(170, 60)
@export var round_reach := Vector2(330, 92)

var _body := StaticBody3D.new()
var _sailing: PaddleSteamer
var _angle: float = 3.6
var _wake: MeshInstance3D


func _ready() -> void:
	add_child(_body)
	var sketch := MeshSketch.new()
	for i: int in stages.size():
		_stage(sketch, stages[i], i == 0)
	ModernParts.add_mesh(self, sketch, Vector3.ZERO, 420.0)
	var moored := PaddleSteamer.new()
	var spot: Vector2 = QuayPlan.spot(stages[0] + 4.0, -stage_out - 5.0 - PaddleSteamer.WIDE)
	moored.position = Vector3(spot.x, 0, spot.y)
	moored.rotation.y = QuayPlan.turn(stages[0]) - PI * 0.5
	add_child(moored)
	_sailing = PaddleSteamer.new()
	add_child(_sailing)
	_wake = _make_wake()
	_sailing.add_child(_wake)
	_sail(0.0)


func _process(delta: float) -> void:
	_sail(delta)


func _sail(delta: float) -> void:
	var way := Vector2(-sin(_angle) * round_reach.x, cos(_angle) * round_reach.y)
	_angle = fposmod(_angle + ship_speed * delta / way.length(), TAU)
	var at: Vector2 = round_middle + Vector2(cos(_angle), sin(_angle)) * round_reach
	_sailing.position = Vector3(at.x, 0.0, at.y)
	_sailing.rotation.y = atan2(-way.x, -way.y)


## Two white strips that spread behind the wheels.
func _make_wake() -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const PARTS: int = 14
	for side: float in [-1.0, 1.0]:
		for i: int in PARTS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var t: float = float(i + corner.y) / PARTS
				var wide: float = lerpf(2.6, 5.0, t)
				tool.set_color(Color(0.86, 0.93, 0.95, 0.55 * pow(1.0 - t, 1.6) * smoothstep(0.0, 0.05, t)))
				tool.set_normal(Vector3.UP)
				tool.add_vertex(Vector3(side * (5.6 + t * 5.5) + (corner.x - 0.5) * wide, 0.05, 1.0 + t * 62.0))
	instance.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.9
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## A pier out to deep water with a wide head, a small hall, rails, posts and lamps.
func _stage(sketch: MeshSketch, along: float, hall: bool) -> void:
	var spot: Vector2 = QuayPlan.spot(along, 0.0)
	# z to the lake, x along the quay.
	var place := Transform3D(Basis(Vector3.UP, QuayPlan.turn(along)), Vector3(spot.x, QuayShape.QUAY, spot.y))
	const HEAD := Vector2(24.0, 5.0)
	var planks: Color = PaddleSteamer.DECK_WOOD * Color(1.1, 1.15, 1.25)
	var pier: float = stage_out - HEAD.y
	for part: Array in [[Vector3(0, 0.02, pier * 0.5 - 0.3), Vector3(6.0, 0.22, pier + 0.9)], [Vector3(0, 0.02, pier + HEAD.y * 0.5), Vector3(HEAD.x, 0.22, HEAD.y)]]:
		BuildingParts.add_box(_body, place * (part[0] as Vector3), part[1], place.basis)
		var size: Vector3 = part[1]
		var count: int = roundi(size.z / 0.24)
		for i: int in count:
			sketch.box(place * ((part[0] as Vector3) + Vector3(0, 0, (i + 0.5 - count * 0.5) * size.z / count)), Vector3(size.x, size.y, size.z / count - 0.02), planks * Color(1.0, 1.0, 1.0) * (0.82 + 0.3 * fposmod(i * 0.381, 1.0)), place.basis)
		sketch.box(place * ((part[0] as Vector3) - Vector3(0, 0.22, 0)), Vector3(size.x - 0.4, 0.3, size.z - 0.4), ModernParts.IRON, place.basis)
	for x: int in 7:
		for z: float in [pier + 0.4, stage_out - 0.2]:
			var foot: Vector3 = place * Vector3((x - 3) * 3.9, 0, z)
			sketch.stick(foot - Vector3.UP * 7.0, foot + Vector3.UP * (0.95 if z > pier + 1.0 and x % 2 == 0 else -0.05), 0.20, 0.17, 8, PaddleSteamer.TEAK * Color(0.8, 0.9, 1.0), true)
	# Rails everywhere but where one goes on board.
	var rails: Array[Array] = [[Vector3(-3.0, 0.13, 0.3), Vector3(-3.0, 0.13, pier)], [Vector3(3.0, 0.13, 0.3), Vector3(3.0, 0.13, pier)], [Vector3(-12.0, 0.13, pier), Vector3(-3.0, 0.13, pier)], [Vector3(3.0, 0.13, pier), Vector3(12.0, 0.13, pier)],
		[Vector3(-12.0, 0.13, pier), Vector3(-12.0, 0.13, stage_out)], [Vector3(12.0, 0.13, pier), Vector3(12.0, 0.13, stage_out)], [Vector3(-12.0, 0.13, stage_out), Vector3(-2.0, 0.13, stage_out)], [Vector3(2.0, 0.13, stage_out), Vector3(12.0, 0.13, stage_out)]]
	for rail: Array in rails:
		var a: Vector3 = place * (rail[0] as Vector3)
		var b: Vector3 = place * (rail[1] as Vector3)
		var count: int = maxi(roundi(a.distance_to(b) / 2.4), 1)
		for i: int in count:
			StreetParts.railing(sketch, a.lerp(b, float(i) / count), a.lerp(b, float(i + 1) / count), 1.02, PaddleSteamer.WHITE, 0.3)
		BuildingParts.add_box(_body, (a + b) * 0.5 + Vector3.UP * 0.6, Vector3(0.1, 1.2, a.distance_to(b)), Basis.looking_at(b - a))
	# A chain where the gangway would be: boarding comes later.
	for i: int in 8:
		var t: float = i / 8.0
		var u: float = (i + 1) / 8.0
		sketch.stick(place * Vector3(-2.0 + 4.0 * t, 1.05 - 0.9 * t * (1.0 - t), stage_out), place * Vector3(-2.0 + 4.0 * u, 1.05 - 0.9 * u * (1.0 - u), stage_out), 0.018, 0.018, 4, PaddleSteamer.RED)
	BuildingParts.add_box(_body, place * Vector3(0, 0.7, stage_out), Vector3(4.0, 1.4, 0.1), place.basis)
	for x: float in [-11.4, 11.4]:
		StreetParts.lamp(sketch, place * Vector3(x, 0.13, pier + 0.5), 3.6)
	if hall:
		_hall(sketch, place * Transform3D(Basis.IDENTITY, Vector3(-7.6, 0.13, pier + 1.5)))


## Tickets, and a roof when it rains.
func _hall(sketch: MeshSketch, place: Transform3D) -> void:
	var size := Vector3(6.4, 2.6, 2.2)
	sketch.box(place * Vector3(0, size.y * 0.5, 0), size, PaddleSteamer.WHITE, place.basis)
	sketch.box(place * Vector3(0, 0.45, 0), Vector3(size.x + 0.06, 0.9, size.z + 0.06), Color(0.10, 0.22, 0.30, 0.3), place.basis)
	ModernParts.hipped(sketch, place.basis, size.y, Vector2(size.x * 0.5 + 0.6, size.z * 0.5 + 0.6), Vector2(size.x * 0.5 - 0.9, 0.1), 1.1, ModernParts.SLATE, place.origin)
	for x: float in [-2.2, 0.0, 2.2]:
		ModernParts.pane(sketch, place * Vector3(x, 1.65, size.z * 0.5 + 0.02), Vector2(1.5, 1.2), place.basis, 0.4)
		ModernParts.pane(sketch, place * Vector3(x, 1.65, -size.z * 0.5 - 0.02), Vector2(1.5, 1.2), place.basis * Basis(Vector3.UP, PI), 0.4)
	BuildingParts.add_box(_body, place * Vector3(0, 1.5, 0), Vector3(size.x, 3.0, size.z), place.basis)
