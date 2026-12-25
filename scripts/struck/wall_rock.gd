class_name WallRock
extends StruckRock
## One boulder of a RockWall: whoever hits it hits the wall.

var wall: RockWall


## half: half its width in metres. bright: as the blocks of the heap around, 1 = weathered.
static func tumbled(middle: Vector3, half: float, turn: Basis, number: int, luck: float, bright: float) -> WallRock:
	var one: LyingRocks.One = LyingRocks.single(middle, half, number, luck)
	one.rock.place.basis = turn
	one.custom = Color(bright, 0.0, luck, 0.0)
	var it := WallRock.new(one)
	it._fallen = true
	return it


func take_hit(hit: Hit) -> StringName:
	return wall.blow_on(self, hit)


func show_blow(hit: Hit, worth: float, done: float) -> void:
	_show_blow(hit, worth, done)


func fall_apart(from: Vector3) -> void:
	_burst(from)


## Whoever set up the wall keeps how far it is.
func _remember() -> void:
	pass
