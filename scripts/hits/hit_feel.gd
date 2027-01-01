class_name HitFeel
extends RefCounted
## What one hears and sees where a blow meets something. One table for all.

## Material -> [sound, volume, pitch], [second sound, volume, pitch] or [], shape of
## the bits, their colour, how many, and share of the shake.
const MATERIALS: Dictionary = {
	&"flesh": [[&"fight_thud", 2.0, 1.0], [&"fight_thud", 0.0, 0.55], WoodChips.Shape.GRIT, Color(0.80, 0.74, 0.62), 6, 1.0],
	&"wood": [[&"arms/clack", 0.0, 0.9], [], WoodChips.Shape.CHIP, Color(0.78, 0.60, 0.36), 12, 1.0],
	&"shield": [[&"arms/shield", 0.0, 1.0], [], WoodChips.Shape.CHIP, Color(0.70, 0.55, 0.34), 6, 1.1],
	&"stone": [[&"tools/stone_lands", 0.0, 1.0], [], WoodChips.Shape.GRIT, Color(0.56, 0.55, 0.52), 9, 1.2],
	&"straw": [[&"arms/blunt", -4.0, 1.2], [&"tools/leaves", -8.0, 1.1], WoodChips.Shape.LEAF, Color(0.80, 0.66, 0.32), 26, 0.8],
	&"clay": [[&"clay_clink", 3.0, 1.0], [&"tools/stone_lands", -6.0, 1.35], WoodChips.Shape.GRIT, Color(0.62, 0.32, 0.18), 14, 0.6],
	&"iron": [[&"tools/iron", 0.0, 1.0], [], WoodChips.Shape.GRIT, Color(1.0, 0.72, 0.30), 8, 1.1],
	&"leaf": [[&"tools/leaves", -4.0, 1.2], [], WoodChips.Shape.LEAF, Color(0.30, 0.46, 0.14), 24, 0.3],
	&"earth": [[&"land_dirt", 0.0, 0.9], [], WoodChips.Shape.GRIT, Color(0.36, 0.25, 0.15), 10, 0.5],
	&"snow": [[&"land_snow", 0.0, 1.0], [], WoodChips.Shape.DUST, Color(0.95, 0.97, 1.0), 8, 0.4],
	&"water": [[&"land_water", 0.0, 1.0], [], WoodChips.Shape.GRIT, Color(0.80, 0.90, 0.95), 14, 0.3],
}


## One blow into several bodies is heard once, not as many times: what has sounded in this picture.
static var _picture: int = -1
static var _sounded: Array[StringName] = []


static func _is_new(what: StringName) -> bool:
	if Engine.get_process_frames() != _picture:
		_picture = Engine.get_process_frames()
		_sounded.clear()
	if what in _sounded:
		return false
	_sounded.append(what)
	return true


static func show(parent: Node, hit: Hit, material: StringName) -> void:
	var it: Array = MATERIALS.get(material, MATERIALS[&"stone"])
	var bits: int = int(it[4] * (0.6 + 0.4 * clampf(hit.strength, 0.4, 2.5)))
	if material == &"flesh":
		Blood.spill(parent, hit)
		if Options.blood and hit.tool not in Hit.BLUNT:
			bits = 0
	var strong: float = clampf(hit.strength, 0.4, 2.5)
	var voices: Array = ArmsSounds.hit(hit.tool, material)
	if voices.is_empty():
		voices = [it[0], it[1]]
	for part: Array in voices if _is_new(material) else []:
		if not part.is_empty():
			SkillSounds.play(parent, part[0], hit.at, float(part[1]) + 3.0 * (strong - 1.0), float(part[2]) * lerpf(1.08, 0.86, clampf(strong * 0.5, 0.0, 1.0)))
	if strong >= ArmsSounds.DEEP_FROM and hit.missile == null and material in [&"flesh", &"wood", &"stone", &"iron", &"shield"] and _is_new(ArmsSounds.DEEP):
		SkillSounds.play(parent, ArmsSounds.DEEP, hit.at, ArmsSounds.DEEP_DB)
	var root: Node = parent.get_tree().current_scene if parent.get_tree().current_scene != null else parent
	var dusty: bool = it[2] == WoodChips.Shape.DUST
	if bits == 0:
		return
	WoodChips.burst(root, hit.at, (hit.out + Vector3.UP * 0.6), it[2], it[3], bits, 1.2 if dusty else 3.2, 0.6 if dusty else 1.0, 60.0, 0.45 if dusty else 1.0)


## All that the table may play.
static func sounds() -> Array[StringName]:
	var ids: Array[StringName] = []
	for row: Array in MATERIALS.values():
		for part: Array in [row[0], row[1]]:
			if not part.is_empty() and part[0] not in ids:
				ids.append(part[0])
	return ids


## How much hand and camera feel it, 1 = usual.
static func weight(material: StringName) -> float:
	return MATERIALS[material][5] if MATERIALS.has(material) else (1.0 if material == Hit.SILENT else 0.0)
