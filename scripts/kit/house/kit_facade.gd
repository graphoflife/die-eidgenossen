class_name KitFacade
extends TownFacade
## Upper floor of a house of the kit. Log walls have no frame of posts.

var look: KitLook


func _init(on: HouseBrush, with: KitLook, wide: float, detailed: bool) -> void:
	super(on, with, wide, detailed)
	look = with


func _window_groups(y: float, with_oriel: bool) -> Array[WallHole]:
	if look.is_blind():
		return []
	var groups: Array[WallHole] = super(y, with_oriel)
	# One window is not like the others: added later, or made smaller.
	if shown and groups.size() > 1 and brush.chance(0.55):
		var odd: WallHole = groups[0 if brush.chance(0.5) else groups.size() - 1]
		odd.lights = 1
		odd.w = look.light.x * 0.72
		odd.h = look.light.y * 0.66
		odd.y += look.light.y * brush.rng.randf_range(0.05, 0.34)
		odd.x += brush.rng.randf_range(-0.15, 0.15)
	return groups


func _board_frame(y: float, z: float) -> void:
	if not look.logs:
		super(y, z)
		return
	# One stronger log carries the floor.
	brush.block(Vector3(0, y + 0.10, z + 0.03), Vector3(width + 0.04, 0.24, 0.16), brush.shade(look.beam * 1.25))


func _shutters(group: WallHole, z: float) -> void:
	var on: HouseBrush = brush
	if look.closed:
		KitShutters.close(on, look, group, z)
		brush = on.unseen()
	if brush.chance(look.shutters):
		super(group, z)
	brush = on


func _without_shutters(group: WallHole, z: float) -> void:
	if look.closed:
		KitShutters.close(brush, look, group, z)


func _herb_box(group: WallHole, z: float) -> void:
	var on: HouseBrush = brush
	if look.nailed:
		brush = on.unseen()
	if brush.chance(look.wealth * 1.3):
		super(group, z)
	brush = on
