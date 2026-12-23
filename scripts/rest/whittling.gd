class_name Whittling
extends Node3D
## Knife and a piece of wood in the hands of someone who sits: long calm cuts
## away from the body, a look at the piece, shavings on the ground.

const CUT_SECONDS: float = 1.5
const CUTS_BEFORE_LOOK: int = 6
const SHAVINGS: int = 28

var _knife: Node3D = Tools.knife()
var _wood := Node3D.new()
var _shavings := MultiMeshInstance3D.new()
var _time: float = 0.0
var _cuts: int = 0
var _was: float = 0.0


func _ready() -> void:
	top_level = true
	add_child(_knife)
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.10, 0), Vector3(0, 0.02, 0), 0.015, 0.014, 7, BuildingParts.OLD_LOG)
	sketch.stick(Vector3(0, 0.02, 0), Vector3(0, 0.15, 0), 0.0125, 0.006, 7, BuildingParts.CUT_WOOD)
	BuildingParts.add_mesh(_wood, sketch)
	add_child(_wood)
	var curl := MeshSketch.new()
	curl.box(Vector3.ZERO, Vector3(0.034, 0.004, 0.008), BuildingParts.CUT_WOOD)
	_shavings.multimesh = MultiMesh.new()
	_shavings.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shavings.multimesh.mesh = curl.commit()
	_shavings.multimesh.instance_count = SHAVINGS
	_shavings.multimesh.visible_instance_count = 0
	_shavings.material_override = BuildingParts.material()
	add_child(_shavings)


func work(delta: float, rest: Resting) -> void:
	_time += delta
	var shown_share: float = smoothstep(0.7, 1.5, _time)
	var beat: float = fposmod(_time / CUT_SECONDS, 1.0)
	var looking: bool = _cuts % (CUTS_BEFORE_LOOK + 2) >= CUTS_BEFORE_LOOK
	var stroke: float = 0.0 if looking else smoothstep(0.12, 0.55, beat) * smoothstep(1.0, 0.72, beat)
	# Both hands before the breastbone, at the height of the lower ribs.
	var chest: Vector3 = rest.motion.chest.origin
	var middle: Vector3 = chest + Vector3(0.0, -0.17, -0.30)
	if looking:
		middle += Vector3(0, 0.06, -0.02)
	var turn: float = 0.6 * sin(_time * 1.1) if looking else 0.0
	var wood: Transform3D = Skill.pointing(middle + Vector3(-0.075, 0.0, 0.03), Vector3(0.62, 0.32, -0.55), Vector3.UP.rotated(Vector3.RIGHT, turn))
	var along: Vector3 = wood.basis.y
	var edge: Vector3 = wood.origin + along * lerpf(0.045, 0.15, stroke)
	var blade: Vector3 = Vector3(-0.80, 0.30, -0.35).normalized()
	var knife: Transform3D = Skill.pointing(edge - blade * 0.12 + Vector3(0.0, 0.022, 0.0), blade, along)
	if looking:
		knife.origin += Vector3(0.05, -0.09, 0.02)
	rest.motion.grips = [wood, knife]
	rest.motion.grip_weight = Vector2.ONE * shown_share
	_wood.global_transform = rest.out(wood)
	_knife.global_transform = rest.out(knife)
	visible = shown_share > 0.4
	if beat < _was:
		_cuts += 1
	if _was < 0.45 and beat >= 0.45 and not looking and visible:
		SkillSounds.play(self, &"lift_leaves", _wood.global_position, -13.0, 1.7)
		_drop_shaving(rest)
	_was = beat


func _drop_shaving(rest: Resting) -> void:
	var shown: int = _shavings.multimesh.visible_instance_count
	var i: int = _cuts % SHAVINGS
	var at: Vector3 = rest.figure.to_global(Vector3(randf_range(-0.14, 0.14), 0.0, randf_range(-0.32, 0.0)))
	at.y = rest.player.global_position.y + 0.008
	_shavings.multimesh.set_instance_transform(mini(i, SHAVINGS - 1), Transform3D(Basis(Vector3.UP, randf() * TAU), at))
	_shavings.multimesh.visible_instance_count = mini(maxi(shown, i + 1), SHAVINGS)
