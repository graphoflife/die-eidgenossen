class_name RockYard
extends Node3D
## Ring of boulders at the foot of the crafts hill, all to be broken. The one
## in the way in and the one in the middle hide crystals.

const MIDDLE := Vector2(40.0, 92.0)
## [aside, further in, half width, kind, number, turn in degrees, lift, luck]; for luck see StruckRock.has_crystal().
const STONES: Array[Array] = [
	[0.0, -4.5, 1.45, 1, 1, 15.0, 0.0, 0.005], [0.0, 1.5, 0.9, 0, 0, 50.0, 0.0, 0.080],
	[-3.75, -4.4, 1.75, 1, 0, 20.0, 0.1, 0.3], [3.80, -4.3, 1.85, 1, 1, 200.0, 0.1, 0.6],
	[-5.4, -1.2, 1.9, 1, 2, 75.0, 0.4, 0.9], [5.5, -1.0, 1.95, 1, 0, 100.0, 0.4, 0.25],
	[-4.9, 2.4, 2.0, 1, 1, 140.0, 0.7, 0.55], [5.0, 2.6, 2.0, 1, 2, 310.0, 0.7, 0.7],
	[-2.9, 5.2, 2.1, 1, 0, 10.0, 1.0, 0.4], [3.0, 5.3, 2.1, 1, 1, 60.0, 1.1, 0.2], [0.2, 6.4, 2.3, 1, 2, 170.0, 1.6, 0.85],
	[-5.7, -5.4, 0.8, 0, 0, 40.0, 0.0, 0.35], [5.9, -5.6, 0.65, 0, 1, 10.0, 0.0, 0.65], [-2.6, -6.3, 0.35, 1, 2, 80.0, 0.0, 0.5], [2.4, -6.6, 0.28, 1, 1, 30.0, 0.0, 0.1]]

var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	WorkRock.forget()
	_lay()


func _lay() -> void:
	for stone: Array in STONES:
		var rock := RockField.Rock.new()
		rock.kind = stone[3]
		rock.number = stone[4]
		rock.radius = stone[2]
		rock.luck = stone[7]
		var at: Vector3 = _shape.on_ground(MIDDLE + Vector2(stone[0], stone[1]))
		at.y += RockShapes.half_height(rock.kind) * rock.radius * 0.62 + float(stone[6])
		rock.place = Transform3D(Basis(Vector3.UP, deg_to_rad(stone[5])).scaled(Vector3(1.0, 1.15, 1.0) * rock.radius), at)
		if LandTraces.here().burst.has(LandTraces.spot(at)):
			continue
		var one := LyingRocks.One.new()
		one.rock = rock
		one.custom = Color(1.0, 0.20, rock.luck, 0.7)
		add_child(StruckRock.new(one))


## The stones that are still whole.
func left() -> Array[StruckRock]:
	var found: Array[StruckRock] = []
	for it: Node in get_children():
		if it is StruckRock and not it.is_queued_for_deletion():
			found.append(it)
	return found


## Most of it is rubble: nobody can practise any more.
func is_used_up() -> bool:
	return left().size() * 2 < STONES.size()


func lay_new() -> void:
	for old: StruckRock in left():
		old.queue_free()
	for spot: Vector3i in LandTraces.here().burst.keys():
		if Vector2(spot.x, spot.z).distance_to(MIDDLE * 10.0) < 100.0:
			LandTraces.here().burst.erase(spot)
	_lay()


## In front of the way in.
static func door() -> Vector2:
	return MIDDLE + Vector2(0.0, -8.0)
