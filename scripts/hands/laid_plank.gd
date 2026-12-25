class_name LaidPlank
extends Node3D
## A plank that somebody has laid down as a bridge or a ramp. It can be walked on
## and taken up again at both ends.

const SECONDS: float = 0.38

var long: float = Plank.LONG
var _ends: Array[Interactable] = []


static func lay(to: Node, from: Transform3D, place: Transform3D, how_long: float) -> LaidPlank:
	var it := LaidPlank.new()
	it.long = how_long
	to.add_child(it)
	it.global_transform = place
	it._come_down(from)
	return it


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		var end := Interactable.new()
		end.text = "Take the plank"
		end.radius = 1.3
		end.position = Vector3(0, 0.3, side * (long * 0.5 - 0.3))
		end.enabled = false
		end.used.connect(_take)
		add_child(end)
		_ends.append(end)


func _come_down(from: Transform3D) -> void:
	var board: Node3D = PlankGap.board(long)
	add_child(board)
	PlankGap.carries(board, false)
	if from.basis.z.dot(global_basis.z) < 0.0:
		from = from.rotated_local(Vector3.UP, PI)
	var rest: Transform3D = global_transform
	# One end stands on the ground already, the other comes down.
	var foot := Vector3(0, 0, long * 0.5)
	var stands: Transform3D = rest.translated_local(foot).rotated_local(Vector3.RIGHT, 0.75).translated_local(-foot)
	board.global_transform = from
	var move: Tween = create_tween()
	move.tween_method(func(share: float) -> void: board.global_transform = from.interpolate_with(stands, share), 0.0, 1.0, SECONDS * 0.55).set_trans(Tween.TRANS_SINE)
	move.tween_method(func(share: float) -> void: board.global_transform = stands.interpolate_with(rest, share), 0.0, 1.0, SECONDS * 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	move.tween_callback(_lies.bind(board))


func _lies(board: Node3D) -> void:
	PlankGap.carries(board, true)
	var tip: Vector3 = to_global(Vector3(0, 0, -long * 0.5 + 0.2))
	SkillSounds.play(self, &"land_wood", tip, 4.0, 0.7)
	SkillSounds.play(self, &"chop", tip, -3.0, 0.55)
	WoodChips.burst(self, tip, Vector3.UP, WoodChips.Shape.DUST, Color(0.75, 0.70, 0.62, 0.5), 8, 1.6, 0.8, 80.0, 0.9)
	Rumble.hit(0.5)
	for end: Interactable in _ends:
		end.enabled = true


func _take() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player.hands.free_hands() < 2:
		player.hands.refuse()
		return
	var plank := Plank.new(long)
	get_parent().add_child(plank)
	plank.global_transform = global_transform
	player.hands.take(plank)
	queue_free()
