class_name HitFeel
extends RefCounted
## What one hears and sees where a blow meets something. One table for all.

## Material -> [sound, volume, pitch], [second sound, volume, pitch] or [], shape of
## the bits, their colour, how many, and share of the shake.
const MATERIALS: Dictionary = {
	&"flesh": [[&"fight_thud", 2.0, 1.0], [&"fight_thud", 0.0, 0.55], WoodChips.Shape.GRIT, Color(0.80, 0.74, 0.62), 6, 1.0],
	&"wood": [[&"chop", 1.0, 1.0], [&"mallet", -6.0, 0.8], WoodChips.Shape.CHIP, Color(0.78, 0.60, 0.36), 12, 1.0],
	&"stone": [[&"fight_boss", 0.0, 1.5], [&"stones_fall", -10.0, 1.9], WoodChips.Shape.GRIT, Color(0.56, 0.55, 0.52), 9, 1.2],
	&"straw": [[&"fight_thud", -2.0, 1.35], [], WoodChips.Shape.LEAF, Color(0.80, 0.66, 0.32), 26, 0.8],
	&"clay": [[&"clay_clink", 3.0, 1.0], [&"stones_fall", -4.0, 2.0], WoodChips.Shape.GRIT, Color(0.62, 0.32, 0.18), 14, 0.6],
	&"iron": [[&"fight_boss", 2.0, 1.2], [&"anvil", -10.0, 1.2], WoodChips.Shape.GRIT, Color(1.0, 0.72, 0.30), 8, 1.1],
	&"leaf": [[&"fight_whoosh", -4.0, 1.5], [], WoodChips.Shape.LEAF, Color(0.30, 0.46, 0.14), 24, 0.3],
	&"earth": [[&"land_dirt", 0.0, 0.9], [], WoodChips.Shape.GRIT, Color(0.36, 0.25, 0.15), 10, 0.5],
	&"snow": [[&"land_snow", 0.0, 1.0], [], WoodChips.Shape.DUST, Color(0.95, 0.97, 1.0), 8, 0.4],
	&"water": [[&"land_water", 0.0, 1.0], [], WoodChips.Shape.GRIT, Color(0.80, 0.90, 0.95), 14, 0.3],
}


static func show(parent: Node, hit: Hit, material: StringName) -> void:
	var it: Array = MATERIALS.get(material, MATERIALS[&"stone"])
	var bits: int = int(it[4] * (0.6 + 0.4 * clampf(hit.strength, 0.4, 2.5)))
	if material == &"flesh":
		Blood.spill(parent, hit)
		if Options.blood and hit.tool not in Hit.BLUNT:
			bits = 0
	var strong: float = clampf(hit.strength, 0.4, 2.5)
	for part: Array in [it[0], it[1]]:
		if not part.is_empty():
			SkillSounds.play(parent, part[0], hit.at, float(part[1]) + 3.0 * (strong - 1.0), float(part[2]) * lerpf(1.08, 0.86, clampf(strong * 0.5, 0.0, 1.0)))
	var root: Node = parent.get_tree().current_scene if parent.get_tree().current_scene != null else parent
	var dusty: bool = it[2] == WoodChips.Shape.DUST
	if bits == 0:
		return
	WoodChips.burst(root, hit.at, (hit.out + Vector3.UP * 0.6), it[2], it[3], bits, 1.2 if dusty else 3.2, 0.6 if dusty else 1.0, 60.0, 0.45 if dusty else 1.0)


## How much hand and camera feel it, 1 = usual.
static func weight(material: StringName) -> float:
	return MATERIALS[material][5] if MATERIALS.has(material) else (1.0 if material == Hit.SILENT else 0.0)
