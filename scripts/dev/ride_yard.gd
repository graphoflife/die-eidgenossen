class_name RideYard
extends Node3D
## The riding ground of the test world: a horse, and low things to jump over.

const PLACE := Vector2(-48.0, 92.0)
## [place seen from PLACE, turn in degrees, kind, height]
const JUMPS: Array[Array] = [
	[Vector2(0, -22), 0.0, &"log", 0.45], [Vector2(22, -30), 35.0, &"hurdle", 0.75], [Vector2(38, -8), 95.0, &"wall", 0.65], [Vector2(20, 16), 160.0, &"hurdle", 0.95], [Vector2(-16, 14), 210.0, &"log", 0.55]]

var ground: PracticeGround
var horse := Horse.new()

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()


func _init(practice: PracticeGround) -> void:
	ground = practice


func _ready() -> void:
	_rng.seed = 145
	for jump: Array in JUMPS:
		_build_jump(PLACE + (jump[0] as Vector2), deg_to_rad(jump[1]), jump[2], jump[3])
	ground.add_station(&"riding", PLACE + Vector2(-5.0, 2.0), 120.0, "Riding", "How it works", HowTo.show.bind(&"riding"))
	horse.position = _shape.on_ground(PLACE, 0.05)
	horse.rotation.y = 0.5
	add_child(horse)
	var up := Interactable.new()
	up.text = "Mount the horse"
	up.radius = 1.9
	up.position.y = 0.6
	horse.add_child(up)
	ground.only_on_foot(up)
	up.used.connect(func() -> void:
		var riding := Riding.new(horse)
		ground.player().go_by(riding)
		Lesson.start(riding, "ride"))


## The horse stands at its place again.
func make_ready() -> void:
	horse.velocity = Vector3.ZERO
	horse.speed = 0.0
	horse.global_position = _shape.on_ground(PLACE, 0.05)
	horse.rotation.y = 0.5


func _build_jump(at: Vector2, turn: float, kind: StringName, high: float) -> void:
	var body := StaticBody3D.new()
	body.position = _shape.on_ground(at)
	body.rotation.y = turn
	add_child(body)
	var s := MeshSketch.new()
	const WIDE: float = 5.0
	match kind:
		&"log":
			s.cut_log(Vector3(-WIDE * 0.5, high * 0.5, 0), Vector3(WIDE * 0.5, high * 0.5 + 0.03, 0.05), high * 0.5, BuildingParts.OLD_LOG, BuildingParts.PLANK, 11)
			BuildingParts.add_box(body, Vector3(0, high * 0.5, 0), Vector3(WIDE, high, high * 0.8))
		&"hurdle":
			for i: int in 7:
				var x: float = lerpf(-WIDE * 0.5, WIDE * 0.5, i / 6.0)
				s.stick(Vector3(x, -0.3, 0), Vector3(x, high + 0.10, 0), 0.034, 0.024, 6, BuildingParts.OLD_LOG, true)
			# Woven hazel.
			var rows: int = int(high / 0.055)
			for row: int in rows:
				var y: float = 0.05 + row * 0.055
				for i: int in 6:
					var a: float = lerpf(-WIDE * 0.5, WIDE * 0.5, i / 6.0)
					var b: float = lerpf(-WIDE * 0.5, WIDE * 0.5, (i + 1) / 6.0)
					var out: float = 0.045 * (1.0 if (i + row) % 2 == 0 else -1.0)
					s.stick(Vector3(a, y, -out), Vector3(b, y + _rng.randf_range(-0.01, 0.01), out), 0.021, 0.019, 5, BuildingParts.shade(BuildingParts.PLANK, _rng) * 0.7)
			BuildingParts.add_box(body, Vector3(0, high * 0.5, 0), Vector3(WIDE, high, 0.14))
		&"wall":
			var y: float = 0.0
			while y < high:
				var row_high: float = _rng.randf_range(0.13, 0.19)
				var x: float = -WIDE * 0.5
				while x < WIDE * 0.5:
					var long: float = _rng.randf_range(0.25, 0.55)
					var tone: Color = BuildingParts.shade(BuildingParts.STONE, _rng)
					s.box(Vector3(x + long * 0.5, y + row_high * 0.5, _rng.randf_range(-0.02, 0.02)), Vector3(long - 0.02, row_high - 0.012, 0.42), tone, Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05)))
					x += long
				y += row_high
			BuildingParts.add_box(body, Vector3(0, high * 0.5, 0), Vector3(WIDE, high, 0.42))
	BuildingParts.add_mesh(body, s)
