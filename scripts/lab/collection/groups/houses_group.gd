extends CollectionGroup
## The building kit: every kind of house, the same house in every region and
## century, and what stands around houses.

const YARD_USUAL := Vector2(9.0, 7.0)


func _init() -> void:
	word = "collection.houses"


func fill() -> void:
	line("collection.kinds")
	for kind: String in KitStyles.data().kinds:
		_house("house." + kind, {"kind": kind})
	add("house.chapel", func() -> Node3D: return Chapel.new(), {"own_body": true, "rooted": true})
	line("collection.regions")
	for region: String in KitStyles.data().regions:
		_house("region." + region, {"region": region, "density": 0.0})
	line("collection.centuries")
	for century: String in KitStyles.data().centuries:
		_house("century." + century, {"century": float(century), "region": "town"})
	line("collection.yard")
	for kind: String in KitYard.KINDS:
		# Crates, barrels and the cart stand among the furniture, as things one can move.
		if HeavyThings.ROOM.has(kind):
			continue
		add("yard." + kind, _yard.bind(kind), {"own_body": true, "rooted": true})


func _house(id: String, wish: Dictionary) -> void:
	add(id, _built.bind(wish.merged({"luck": 7})), {"own_body": true, "rooted": true})


func _built(wish: Dictionary) -> Node3D:
	var house := KitHouse.new(KitWish.from(wish), Vector2.ZERO, 0.0, func(_at: Vector2) -> float: return 0.0)
	house.draw()
	return house.node()


func _yard(kind: String) -> Node3D:
	var size: Vector2 = KitYard.KINDS[kind] if KitYard.KINDS[kind] != Vector2.ZERO else YARD_USUAL
	var yard := KitYard.new(func(_at: Vector2) -> float: return 0.0)
	yard.draw({"kind": kind, "at": [0.0, 0.0], "facing": 0.0, "size": [size.x, size.y]})
	var made := Node3D.new()
	yard.add_to(made)
	return made
