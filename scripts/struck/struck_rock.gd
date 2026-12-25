class_name StruckRock
extends Node3D
## A rock of the land that somebody hits. Cracks grow with every blow, then it
## bursts into pieces. Sometimes a crystal was inside.

signal burst

const GROUP: StringName = &"struck_rocks"
## Good blows with a pickaxe: per metre of half its width, least and most.
const BLOWS_PER_METRE: float = 3.4
const FEWEST: int = 2
const MOST: int = 5
## Share of the rocks that hide a crystal.
const CRYSTALS: float = 0.16
const GREY := Color(0.58, 0.55, 0.48)

var health: float = 3.0
## Most pieces it bursts into.
var most_pieces: int = 14

var _one: LyingRocks.One
var _full: float = 3.0
var _picture: MultiMeshInstance3D
## Lies as it fell, like the blocks of a rockfall.
var _fallen: bool = false
var _cracks := ShaderMaterial.new()
var _shaken: float = 9.0
var _shaken_way := Vector3.RIGHT


func _init(one: LyingRocks.One) -> void:
	add_to_group(GROUP)
	_one = one
	var much: float = Levels.pick(&"quarrying", 1.0, 1.6, 3.0)
	_full = float(roundi(clampi(roundi(one.radius() * BLOWS_PER_METRE), FEWEST, MOST) * much))
	health = _full


func _ready() -> void:
	var rock: RockField.Rock = _one.rock
	global_position = _one.foot()
	_picture = WorkRock.draw(RockShapes.mesh(rock.kind, rock.number, 2 if rock.radius > 0.55 else 1), false)
	_picture.multimesh.set_instance_custom_data(0, _one.custom)
	_picture.basis = rock.place.basis
	if _fallen:
		_picture.material_override = WorkRock.fallen_look()
	_cracks.shader = preload("res://shaders/rock_cracks.gdshader")
	_cracks.set_shader_parameter(&"luck", rock.luck)
	_picture.material_overlay = _cracks
	add_child(_picture)
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = Transform3D(rock.place.basis, Vector3.ZERO) * RockShapes.hull(rock.kind, rock.number)
	form.shape = hull
	body.add_child(form)
	add_child(body)
	LyingRocks.take(_one)
	FirstBlow.prepare(self)


func take_hit(hit: Hit) -> StringName:
	var worth: float = hit.bite(&"stone")
	if health <= 0.0 or worth <= 0.0 or hit.missile != null:
		return &"stone"
	health -= worth
	_show_blow(hit, worth, 1.0 - clampf(health / _full, 0.0, 1.0))
	if health <= 0.05:
		_burst(hit.way)
	return Hit.SILENT


## done: how much of the work is behind one, 0-1.
func _show_blow(hit: Hit, worth: float, done: float) -> void:
	shake(hit.way, done)
	SkillSounds.play(self, &"anvil", hit.at, lerpf(-12.0, -3.0, minf(worth, 1.0)), lerpf(0.85, 0.55, done))
	SkillSounds.play(self, &"land_stone", hit.at, lerpf(-2.0, 5.0, minf(worth, 1.0)), lerpf(1.3, 0.8, done))
	WoodChips.burst(self, hit.at, -hit.way + Vector3.UP * 0.6, WoodChips.Shape.GRIT, GREY, 8 + int(16.0 * minf(worth, 1.0)), 4.0, 1.2, 50.0, 1.6)
	WoodChips.burst(self, hit.at, -hit.way, WoodChips.Shape.DUST, Color(0.60, 0.57, 0.50, 0.4), 4, 1.2, 0.8, 60.0, 0.8)


func shake(from: Vector3, done: float) -> void:
	_shaken = 0.0
	_shaken_way = Vector3(from.x, 0, from.z).normalized()
	_cracks.set_shader_parameter(&"open", done)


func _process(delta: float) -> void:
	if _shaken < 0.4:
		_shaken += delta
		_picture.position = _shaken_way * 0.035 * sin(_shaken * 55.0) * exp(-_shaken * 11.0)


static func has_crystal(luck: float) -> bool:
	return fposmod(luck * 13.7, 1.0) < CRYSTALS


func _burst(way: Vector3) -> void:
	health = 0.0
	var size: float = _one.radius()
	var middle: Vector3 = global_position
	SkillSounds.play(self, &"thunder_near", middle, 0.0, 2.1, 1.0)
	SkillSounds.play(self, &"land_stone", middle, 11.0, 0.42)
	SkillSounds.play(self, &"far_rockfall", middle, 2.0, 1.5, 1.6)
	WoodChips.burst(get_parent(), middle, Vector3.UP, WoodChips.Shape.DUST, Color(0.62, 0.59, 0.52, 0.6), 22, 3.0, 1.8, 90.0, 1.4 + size)
	WoodChips.burst(get_parent(), middle, Vector3.UP, WoodChips.Shape.GRIT, GREY, 40, 6.0, 1.4, 70.0, 2.2)
	for i: int in mini(clampi(int(6.0 + size * 7.0), 7, 14), most_pieces):
		var out: Vector3 = Vector3(randfn(0, 1), randf_range(0.1, 1.2), randfn(0, 1)).normalized()
		var piece: LoosePiece = LoosePiece.stone(RockShapes.Kind.SPLINTER if i % 3 == 0 else RockShapes.Kind.BLOCK, i % RockShapes.PER_KIND, size * randf_range(0.20, 0.42), _one.rock.luck)
		get_parent().add_child(piece)
		piece.global_position = middle + out * size * 0.5 + Vector3.UP * 0.1
		piece.fling(out * randf_range(1.5, 3.8) + way * 0.8 + Vector3.UP * randf_range(1.2, 3.0))
	if has_crystal(_one.rock.luck):
		var find: LoosePiece = LoosePiece.crystal(0.055)
		get_parent().add_child(find)
		find.global_position = middle + Vector3.UP * 0.4
		find.fling(-way * 0.8 + Vector3.UP * 4.2)
		SkillSounds.play(self, &"clay_clink", middle, 6.0, 1.7)
	_remember()
	burst.emit()
	queue_free()


## Gone on the next visit, too.
func _remember() -> void:
	LandTraces.here().burst[LandTraces.spot(global_position)] = true
