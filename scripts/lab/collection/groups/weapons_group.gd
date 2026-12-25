extends CollectionGroup
## Everything of the gear, upright as the hand holds it.

const SIDE: float = PI * 0.5


func _init() -> void:
	word = "collection.weapons"


func fill() -> void:
	line("collection.weapons")
	for id: StringName in Gear.ALL:
		if id != &"fist":
			add("weapon." + id, func() -> Node3D: return Gear.model(id), {"given": Gear.INFO[id].name, "turn": SIDE})
	line("collection.practice")
	add("weapon.wooden_sword", func() -> Node3D: return Tools.sword(true), {"turn": SIDE})
	add("weapon.buckler", func() -> Node3D: return FightTools.buckler())
	add("weapon.arrow", func() -> Node3D: return Tools.arrow(false))
	add("weapon.bolt", func() -> Node3D: return Tools.arrow(true))
