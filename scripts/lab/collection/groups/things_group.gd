extends CollectionGroup
## Furniture, household things, what one carries, heavy things, tools, instruments.

const WORKSHOPS: Array[GDScript] = [preload("res://scripts/skills/tools.gd"), preload("res://scripts/skills/craft_tools.gd"), preload("res://scripts/skills/fight/fight_tools.gd")]
## Shown as weapons.
const ALSO_WEAPONS: Array[String] = ["pick", "buckler"]


func _init() -> void:
	word = "collection.things"


func fill() -> void:
	line("collection.furniture")
	add("thing.table", func() -> Node3D: return _table(false), {"own_body": true})
	add("thing.laid_table", func() -> Node3D: return _table(true), {"own_body": true})
	add("thing.home", func() -> Node3D: return KitHomeThings.new(), {"own_body": true, "rooted": true})
	add("thing.inn", _inn, {"own_body": true, "rooted": true})
	line("collection.household")
	for made: String in makers(StreetProps, ["sketch", "place", "rng"], &""):
		add("thing." + made, drawn.bind(func(sketch: MeshSketch, rng: RandomNumberGenerator) -> void: (StreetProps as GDScript).call(made, sketch, Transform3D.IDENTITY, rng)))
	add("thing.bench", drawn.bind(func(sketch: MeshSketch, rng: RandomNumberGenerator) -> void: StreetProps.bench(sketch, Transform3D.IDENTITY, 1.7, rng)))
	add("thing.firewood", drawn.bind(func(sketch: MeshSketch, rng: RandomNumberGenerator) -> void: StreetProps.firewood(sketch, Transform3D.IDENTITY, rng, 1.8)))
	add("thing.pot", drawn.bind(func(sketch: MeshSketch, rng: RandomNumberGenerator) -> void: StreetProps.pot(sketch, Vector3.ZERO, rng)))
	add("thing.well", drawn.bind(func(sketch: MeshSketch, rng: RandomNumberGenerator) -> void: StreetProps.well(sketch, Transform3D.IDENTITY, rng, BuildingParts.STONE)))
	add("thing.ladder", func() -> Node3D: return Ladder.new())
	line("collection.carried")
	for script: GDScript in heirs(&"Carried"):
		var called: String = String(script.get_global_name()).to_snake_case()
		if called not in ["throwable", "bomb"]:
			add("thing." + called, func() -> Node3D: return script.new())
	for kind: String in Throwable.Kind:
		add("thing.thrown_" + kind.to_lower(), func() -> Node3D: return Throwable.new(Throwable.Kind[kind]))
	line("collection.heavy")
	for kind: HeavyThing.Kind in HeavyThing.KINDS:
		add("thing.heavy_" + str(HeavyThing.KINDS[kind].name), func() -> Node3D: return HeavyThing.new(kind))
	line("collection.tools")
	for script: GDScript in WORKSHOPS:
		for made: String in makers(script, [], &"Node3D"):
			if not Gear.ALL.has(StringName(made)) and made not in ALSO_WEAPONS or (made == "hook" and script == WORKSHOPS[1]):
				add("tool." + made, func() -> Node3D: return script.call(made))
	line("collection.instruments")
	var instruments: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Instrument.FILE))
	var second: Array = instruments.values().map(func(one: Dictionary) -> String: return one.get("companion", ""))
	for id: String in instruments:
		if id not in second:
			add("instrument." + id, func() -> Node3D: return InstrumentHold.make(StringName(id)))


## With two beams, so that hams and herbs do not hang from nothing.
func _inn() -> Node3D:
	var inn := KitInnThings.new()
	var beams := MeshSketch.new()
	var high: float = inn.room.y - 0.10
	beams.box(Vector3(inn.room.x * 0.5 - 1.6, high, 1.1), Vector3(0.7, 0.14, 2.5), BuildingParts.PLANK)
	beams.box(Vector3(-inn.room.x * 0.5 + 2.7, high, -0.75), Vector3(4.0, 0.14, 0.3), BuildingParts.PLANK)
	BuildingParts.add_mesh(inn, beams)
	return inn


func _table(laid: bool) -> Node3D:
	var table := KitTable.new()
	table.places = 4 if laid else 0
	table.linen = laid
	table.with_candle = laid
	return table
