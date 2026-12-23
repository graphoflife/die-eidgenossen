class_name Quarrying
extends Skill
## Work with pickaxe, wedges and hammer on a WorkRock. Aim key: look closely
## and see where the rock would give way; use key while looking: knock and
## listen. Otherwise hold the use key to lift, let go at the top to strike. A
## short lift is a light tap.

@export var effort_good: float = 0.050
@export var effort_bad: float = 0.095
@export var reach: float = 1.75
@export var stands_off: float = 0.98
## Seconds of looking after which a place is understood.
@export var look_seconds: float = 0.55

var swing := HeavySwing.new()
var rock: WorkRock
var spot: WorkRock.Spot

var _tools: Dictionary = {}
var _marks: Array[MeshInstance3D] = []
var _survival: Survival
var _reading: float = 0.0
var _knocked: float = 0.0
var _side := Vector3.BACK
var _told: Dictionary = {}


func _begin() -> void:
	_tools = {&"pick": CraftTools.pick(), &"hammer": CraftTools.sledge()}
	for tool: Node3D in _tools.values():
		tool.top_level = true
		add_child(tool)
	_survival = player.get_node("Survival")
	swing.top_after = 0.56
	swing.top_lasts = 0.25
	for i: int in 6:
		_marks.append(_make_mark())


func _end() -> void:
	swing.stop()


func _wait(_delta: float) -> void:
	swing.stop()
	hud.spread = -1.0
	for mark: MeshInstance3D in _marks:
		mark.hide()


func _work(delta: float) -> void:
	_find_rock()
	var reads: bool = Input.is_action_pressed(&"aim") and not swing.busy()
	_reading = move_toward(_reading, 1.0 if reads else 0.0, delta * 5.0)
	_knocked = maxf(_knocked - delta * 4.0, 0.0)
	if not swing.busy():
		spot = _seen_spot()
	if spot != null and reads:
		_study(delta)
	_show_marks(reads)
	var struck: bool = swing.advance(delta, held(), spot != null and not reads)
	hud.spread = swing.ring()
	player.rooted = swing.busy()
	player.facing = NAN
	player.speed_limit = player.walk_speed * (0.55 if reads else 1.0)
	if swing.busy() and spot != null:
		_stand_right(delta)
	if struck and spot != null:
		_strike()
	if rock != null and not swing.busy():
		var offer: String = rock.offer()
		if offer != "":
			Prompt.offer(offer)
			if Input.is_action_just_pressed(&"interact"):
				rock.use_hands()
	_pose(delta)


# --- Looking ------------------------------------------------------------------------

func _find_rock() -> void:
	if swing.busy():
		return
	rock = null
	var nearest: float = 4.0
	for node: Node in get_tree().get_nodes_in_group(WorkRock.GROUP):
		var one := node as WorkRock
		var far: float = one.global_position.distance_to(player.global_position)
		if far < nearest:
			nearest = far
			rock = one


## The open spot within reach that lies closest to the middle of the view.
func _seen_spot() -> WorkRock.Spot:
	if rock == null:
		return null
	var camera: Camera3D = get_viewport().get_camera_3d()
	var from: Vector3 = camera.global_position
	var ahead: Vector3 = -camera.global_basis.z
	var best: WorkRock.Spot = null
	var least: float = 0.75
	for one: WorkRock.Spot in rock.spots:
		if not one.open:
			continue
		var at: Vector3 = rock.to_global(one.at)
		if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() > reach:
			continue
		var off: float = ahead.angle_to(at - from)
		if off < least:
			least = off
			best = one
	return best


func _study(delta: float) -> void:
	spot.known += delta
	_say_once("rock_read", 5.0)
	if pressed() and _knocked <= 0.1:
		_knocked = 1.0
		spot.known = maxf(spot.known, look_seconds)
		var hollow: float = rock.knock(spot)
		var at: Vector3 = rock.to_global(spot.at)
		sound(&"mallet" if hollow > 0.3 else &"anvil", at, lerpf(-9.0, 3.0, hollow), lerpf(1.9, 0.55, hollow))
		if hollow > 0.9:
			_say_once("rock_hollow", 4.0)


func _make_mark() -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.055
	ring.outer_radius = 0.068
	ring.rings = 20
	ring.ring_segments = 4
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	var mark := MeshInstance3D.new()
	mark.mesh = ring
	mark.material_override = paint
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.top_level = true
	mark.visible = false
	add_child(mark)
	return mark


## Pale ring: not yet looked at. Warm: gives way. Grey-blue: only skin.
func _show_marks(reads: bool) -> void:
	for i: int in _marks.size():
		var mark: MeshInstance3D = _marks[i]
		var one: WorkRock.Spot = rock.spots[i] if rock != null and i < rock.spots.size() else null
		mark.visible = one != null and one.open and (reads or one == spot)
		if not mark.visible:
			continue
		mark.global_transform = Skill.pointing(rock.to_global(one.at + one.out * 0.03), rock.global_basis * one.out, Vector3.UP)
		mark.scale = Vector3.ONE * (1.35 if one == spot else 0.8)
		var color := Color(0.95, 0.93, 0.86, 0.55)
		if one.known >= look_seconds:
			color = Color(1.0, 0.62, 0.20, 0.95) if rock.knock(one) > 0.3 or (one.worth > 0.5 and not rock is CrystalCleft) else Color(0.50, 0.60, 0.72, 0.6)
		(mark.material_override as StandardMaterial3D).albedo_color = color


# --- The blow -----------------------------------------------------------------------

func _stand_right(delta: float) -> void:
	var at: Vector3 = rock.to_global(spot.at)
	if swing.state == HeavySwing.State.LIFT:
		# In front of the rock, whatever the slope of its skin.
		_side = rock.global_basis.z
	var goal: Vector3 = at + _side * (stands_off if rock.tool() == &"pick" else stands_off - 0.12)
	var share: float = 1.0 - exp(-7.0 * delta)
	var here: Vector3 = player.global_position
	player.global_position = Vector3(lerpf(here.x, goal.x, share), here.y, lerpf(here.z, goal.z, share))
	player.facing = atan2(_side.x, _side.z) - 0.10


func _strike() -> void:
	var tired: float = smoothstep(0.02, 0.25, _survival.stamina)
	var force: float = swing.power * lerpf(0.5, 1.0, tired) * (1.0 - 0.45 * influence.unsteady() * randf())
	var at: Vector3 = rock.to_global(spot.at)
	var out_of: Vector3 = rock.global_basis * spot.out
	var hammer: bool = rock.tool() == &"hammer"
	var result: StringName = rock.strike(spot, force, swing.good)
	_survival.spend(effort_bad if result == &"bad" else effort_good * lerpf(0.4, 1.0, minf(force, 1.0)))
	match result:
		&"good":
			if not hammer:
				sound(&"anvil", at, -5.0 if swing.good else -16.0, 0.62)
				if swing.good:
					sound(&"land_stone", at, 0.0, 1.5)
			WoodChips.burst(self, at, out_of, WoodChips.Shape.GRIT, Color(0.58, 0.55, 0.48), int(4 + 14 * force), 1.2 + 2.0 * force, 1.4, 50.0)
			if swing.good and not hammer:
				_say_once("rock_good", 4.0)
		&"bad":
			sound(&"anvil", at, 3.0, 1.75)
			WoodChips.burst(self, at, out_of, WoodChips.Shape.CHIP, Color(1.0, 0.74, 0.30), 9, 4.5, 0.5, 60.0, 0.35)
			# The handle jars in the hands.
			player.stagger(0.22, _side * 0.6)
			if rock is SplitRock and not hammer:
				_say_once("rock_wrong", 4.0)
			elif rock is CrystalCleft and spot.worth < 0.5:
				_say_once("rock_full", 4.0)
		_:
			sound(&"anvil", at, -14.0, 1.5)
			WoodChips.burst(self, at, out_of, WoodChips.Shape.GRIT, Color(0.58, 0.55, 0.48), 3, 1.0, 1.0, 40.0)


func _say_once(group: String, seconds: float) -> void:
	var key: String = group + (str(rock.get_instance_id()) if rock != null else "")
	if _told.has(key):
		return
	_told[key] = true
	Lines.say(group, seconds)


# --- Pose ----------------------------------------------------------------------------

func _pose(delta: float) -> void:
	var name_now: StringName = rock.tool() if rock != null else &"pick"
	for id: StringName in _tools:
		(_tools[id] as Node3D).visible = id == name_now
	var tool: Node3D = _tools[name_now]
	var hammer: bool = name_now == &"hammer"
	var rest: Transform3D = Skill.pointing(Vector3(0.21, 0.96, -0.24), Vector3(-0.62, 0.62, -0.36), Vector3(-0.4, -0.3, -0.8))
	var hit: Transform3D = rest
	var lifted: Transform3D = Skill.pointing(Vector3(0.15, 1.56, -0.18), Vector3(0.14, 0.62, 0.74), Vector3(0, 0.76, -0.62))
	var between: Transform3D = Skill.pointing(Vector3(0.10, 1.44, -0.48), Vector3(0.05, 0.94, -0.30), Vector3(0, -0.3, -0.95))
	if spot != null and (swing.busy() or _reading > 0.0):
		var into: Transform3D = figure.global_transform.affine_inverse()
		var at: Vector3 = into * (rock.to_global(spot.at + spot.out * (0.10 * (1.0 - spot.depth) if hammer else 0.0)))
		var out_of: Vector3 = (into.basis * (rock.global_basis * spot.out)).normalized()
		var edge: Vector3 = (-out_of + Vector3(0, -0.15, 0)).normalized()
		# The handle comes from the hands, square to the iron.
		var hands := Vector3(0.05, clampf(at.y - 0.10, 0.70, 1.25), -0.30)
		var handle: Vector3 = at - edge * (0.085 if hammer else 0.29) - hands
		handle = (handle - edge * handle.dot(edge) * 0.92).normalized()
		hit = Skill.pointing(at - edge * (0.085 if hammer else 0.30) - handle * (0.575 if hammer else 0.565), handle, edge)
		if not swing.busy():
			# Knocking: the iron touches the rock lightly.
			var close: Transform3D = hit.translated(out_of * lerpf(0.10, 0.0, _knocked))
			rest = rest.interpolate_with(close, smoothstep(0.0, 1.0, _reading))
	var now: Transform3D = swing.pose(delta, rest, hit, lifted, between)
	tool.global_transform = out(now)
	hold(now, -0.16, 0.06 + (0.18 * swing.up() if swing.busy() else 0.12))
	motion.twist = lerpf(motion.twist, (0.10 - 0.25 * swing.up()) if swing.busy() else 0.0, 1.0 - exp(-16.0 * delta))
