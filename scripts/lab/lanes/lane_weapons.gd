extends "res://scripts/lab/lanes/lane_sword.gd"
## The other weapons: a plate for each, and what shows its strong point: five
## straw men in a half round, two behind each other, one alone, and people who
## fight back in the ring behind.

## Weapon, its place in the row of plates, letter on it.
const RACK: Array[Array] = [
	[&"two_hander", -6.4, "1"], [&"halberd", -4.5, "2"], [&"spear", -2.6, "3"],
	[&"dagger", 2.6, "4"], [&"cudgel", 4.5, "5"], [&"fist", 6.4, "6"],
]
const ROW: float = -6.0
const ROUND := Vector2(-4.4, -9.6)

var _says: Label3D


func _init() -> void:
	super()
	id = &"weapons"
	title = "Other weapons"
	title_de = "Andere Waffen"
	weapon = &"two_hander"


func furnish() -> void:
	_mark_ring()
	add_pad(&"one", Vector3(-2.4, 0, -15.2), "A", fight.bind(1), "", {title = "Fight one", title_de = "Gegen einen"})
	add_pad(&"three", Vector3(2.4, 0, -15.2), "B", fight.bind(3), "", {title = "Fight three", title_de = "Gegen drei"})
	for one: Array in RACK:
		add_pad(one[0], Vector3(one[1], 0, ROW), one[2], take.bind(one[0]), tr(Gear.INFO[one[0]].name))
	_says = LabParts.sign_at(self, "", Vector3(0, 3.0, -9.5), 0.26)


func put_up_loose(to: Node3D) -> void:
	_straw.clear()
	_fighters.clear()
	for i: int in 5:
		var turn: float = PI * (0.1 + 0.2 * i)
		_put_straw(to, Vector3(ROUND.x + cos(turn) * 1.7, 0, ROUND.y - sin(turn) * 1.7))
	for i: int in 2:
		_put_straw(to, Vector3(4.4, 0, -9.8 - i * 0.95))
	_put_straw(to, Vector3(6.6, 0, -9.8))


func _put_straw(to: Node3D, at: Vector3) -> void:
	var one := StrawMan.new()
	one.position = at
	to.add_child(one)
	_straw.append(one)


func arrive(who: Player) -> void:
	super(who)
	_show()


func take(which: StringName) -> void:
	weapon = which
	arrive(player())


func paint_pads() -> void:
	super()
	_show()


func _show() -> void:
	for one: Array in RACK:
		_pads[one[0]].is_chosen = one[0] == weapon
		_pads[one[0]].words = tr(Gear.INFO[one[0]].name)
	_says.text = tr(Gear.INFO[weapon].text)
