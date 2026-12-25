class_name HungLantern
extends Node3D
## A lantern at somebody's belt, only by night. Hang it below a QuietPerson; it
## goes where the body goes, also when that runs or fights, and out when it falls.

## Seen from the feet of the body, metres.
const AT := Vector3(-0.27, 0.50, -0.16)
## Lit while the sun stands lower than this, degrees.
const LIT_BELOW: float = -1.0

var _lantern := Lantern.new()


func _ready() -> void:
	# After the figure has moved.
	process_priority = 5
	add_child(_lantern)
	# Nobody can take it from the belt.
	_lantern.state = Carried.State.HELD
	var gleam := FarGlow.new()
	gleam.position.y = 0.13
	_lantern.add_child(gleam)
	for group: StringName in _lantern.get_groups():
		_lantern.remove_from_group(group)
	_lantern.find_children("*", "OmniLight3D", true, false)[0].add_to_group(CaveGloom.LAMPS)


func is_lit() -> bool:
	return _lantern.visible and _lantern.lit


func _process(_delta: float) -> void:
	var one: QuietPerson = get_parent()
	var figure: Figure = one.talker().figure
	_lantern.visible = one.is_here() and DayClock.sun_height() < LIT_BELOW
	var body: Transform3D = figure.blow.held() if figure.blow != null else figure.global_transform.orthonormalized()
	if figure.blow != null and figure.blow.is_down():
		if _lantern.lit:
			_lantern.put_out()
			_lantern.global_transform = body.translated_local(Vector3(AT.x - 0.4, 0.02, 0.0))
	else:
		if not _lantern.lit:
			_lantern.light_up()
		_lantern.global_transform = body.translated_local(AT)
