class_name RockYard
extends Node3D
## Ring of boulders at the foot of the crafts hill. A split rock closes the way
## in; at the back is a face with a band of quartz.

const MIDDLE := Vector2(40.0, 92.0)
## [aside, further in, half width, kind, number, turn in degrees, lift]
const STONES: Array[Array] = [
	[-3.75, -4.4, 1.75, 1, 0, 20.0, 0.1], [3.80, -4.3, 1.85, 1, 1, 200.0, 0.1],
	[-5.4, -1.2, 1.9, 1, 2, 75.0, 0.4], [5.5, -1.0, 1.95, 1, 0, 100.0, 0.4],
	[-4.9, 2.4, 2.0, 1, 1, 140.0, 0.7], [5.0, 2.6, 2.0, 1, 2, 310.0, 0.7],
	[-2.9, 5.2, 2.1, 1, 0, 10.0, 1.0], [3.0, 5.3, 2.1, 1, 1, 60.0, 1.1], [0.2, 6.4, 2.3, 1, 2, 170.0, 1.6],
	[-5.7, -5.4, 0.8, 0, 0, 40.0, 0.0], [5.9, -5.6, 0.65, 0, 1, 10.0, 0.0], [-2.6, -6.3, 0.35, 1, 2, 80.0, 0.0], [2.4, -6.6, 0.28, 1, 1, 30.0, 0.0]]

var split_rock := SplitRock.new(Vector3(1.75, 1.10, 1.0), 5)
var cleft := CrystalCleft.new(Vector3(1.75, 1.45, 0.8), 11)

var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	WorkRock.forget()
	var body := StaticBody3D.new()
	add_child(body)
	for stone: Array in STONES:
		var kind: int = stone[3]
		var wide: float = stone[2]
		var at: Vector3 = _shape.on_ground(MIDDLE + Vector2(stone[0], stone[1]))
		at.y += RockShapes.half_height(kind) * wide * 0.62 + float(stone[6])
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(stone[5])).scaled(Vector3(wide, wide * 1.15, wide)), at)
		var instance: MultiMeshInstance3D = WorkRock.draw(RockShapes.mesh(kind, stone[4], 2), false, fposmod(wide * 7.3, 1.0))
		instance.multimesh.set_instance_transform(0, Transform3D(place.basis, Vector3.ZERO))
		instance.position = at
		add_child(instance)
		var form := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = Transform3D(place.basis, Vector3.ZERO) * RockShapes.hull(kind, stone[4])
		form.shape = hull
		form.position = at
		body.add_child(form)
	_stand(split_rock, Vector2(0.0, -4.5), 0.82)
	_stand(cleft, Vector2(0.0, 3.45), 1.02)


## Both look towards the way in, to the north.
func _stand(rock: WorkRock, off: Vector2, up: float) -> void:
	rock.position = _shape.on_ground(MIDDLE + off, up)
	rock.rotation.y = PI
	add_child(rock)


## In front of the closed way in.
static func door() -> Vector2:
	return MIDDLE + Vector2(0.0, -8.0)
