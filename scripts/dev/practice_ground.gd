class_name PracticeGround
extends Node3D
## Puts up the stations of the test world and hands out the skills.

var smithy: SmithyPlace
var herbs: Node3D
var stations: Dictionary = {}

var _shape: TerrainShape
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_shape = TerrainShape.shared()
	_rng.seed = 78
	add_child(MovesYard.new())
	add_child(CraftsGround.new())
	add_child(MusicYard.new())
	add_child(FightYard.new())
	add_child(HuntYard.new())
	_fishing()
	_herbs()
	_shooting()
	_smithy()
	_tavern()
	add_child(SkiYard.new(self))
	add_child(LakeYard.new(self))
	add_child(RideYard.new(self))
	add_child(RestCorner.new())


func player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


## For stations that live in files of their own.
func add_station(id: StringName, at: Vector2, turn: float, title: String, offer: String, start: Callable) -> Station:
	return _station(id, at, turn, title, offer, start)


func _station(id: StringName, at: Vector2, turn: float, title: String, offer: String, start: Callable) -> Station:
	var station := Station.new(_shape.on_ground(at), turn, title, offer)
	station.used.connect(start)
	add_child(station)
	stations[id] = station
	return station


## Pier and rod: scripts/dev/fishing_corner.gd.
func _fishing() -> void:
	var corner := FishingCorner.new()
	add_child(corner)
	corner.station.used.connect(func() -> void: player().take_up(Fishing.new()))
	stations[&"fishing"] = corner.station


## Good plants and their doubles, mixed.
func _herbs() -> void:
	var middle := Vector2(-14.0, 34.0)
	_station(&"foraging", middle + Vector2(0, -6.0), 180.0, "Herbs", "Take knife and basket", _forage)
	_station(&"judge", middle + Vector2(3.2, -6.0), 180.0, "Brother Burkart", "Show the basket, then eat", _judge_basket).always = true
	herbs = Node3D.new()
	add_child(herbs)
	_grow_herbs()


func _grow_herbs() -> void:
	for old: Node in herbs.get_children():
		old.queue_free()
	var middle := Vector2(-14.0, 34.0)
	var kinds: Array = Plants.KINDS.keys()
	for i: int in 24:
		var at: Vector2 = middle + Vector2((i % 6 - 2.5) * 1.9 + _rng.randf_range(-0.5, 0.5), floorf(i / 6.0) * 1.9 - 2.0 + _rng.randf_range(-0.5, 0.5))
		var kind: StringName = kinds[(i * 5 + _rng.randi_range(0, 1)) % kinds.size()]
		var plant: Node3D = Plants.draw(kind, i)
		plant.set_meta(&"kind", kind)
		herbs.add_child(plant)
		plant.position = _shape.on_ground(at)
		plant.rotation.y = _rng.randf() * TAU


func _forage() -> void:
	if herbs.get_child_count() < 8:
		_grow_herbs()
	var skill := Foraging.new()
	for plant: Node in herbs.get_children():
		if not plant.is_queued_for_deletion():
			skill.field.append({node = plant, kind = plant.get_meta(&"kind")})
	player().take_up(skill)


func _judge_basket() -> void:
	var skill := player().skill as Foraging
	if skill == null or skill.basket.is_empty():
		Prompt.tell("The basket is empty.")
		return
	var worth: Vector2i = skill.judge()
	Lines.say("herb_bad" if worth.y > 0 else "herb_good", 4.0)
	skill.eat()


func _shooting() -> void:
	_station(&"bow", Vector2(17.5, -11.0), 0.0, "Bow", "Take the bow", func() -> void: _shoot(false))
	_station(&"crossbow", Vector2(22.5, -11.0), 0.0, "Crossbow", "Take the crossbow", func() -> void: _shoot(true))
	var sketch := MeshSketch.new()
	var spots: Array[Vector3] = [Vector3(15, 0, -28), Vector3(20, 0, -40), Vector3(26, 0, -58)]
	for i: int in spots.size():
		var foot: Vector3 = _shape.on_ground(Vector2(spots[i].x, spots[i].z))
		for side: float in [-0.35, 0.35]:
			sketch.stick(foot + Vector3(side, -0.2, -0.35), foot + Vector3(side * 0.4, 1.95, -0.10), 0.04, 0.03, 6, BuildingParts.OLD_LOG)
		_target(foot + Vector3(0, 1.25, 0.05), 0.0)
		add_child(Station.write("%d m" % int(absf(spots[i].z) - 14.0), foot + Vector3(0.95, 0.5, 0), 0.0, 0.006))
	# One that moves, on a rail.
	var rail: Vector3 = _shape.on_ground(Vector2(34, -36))
	for side: float in [-4.0, 4.0]:
		sketch.stick(rail + Vector3(side, -0.2, -0.2), rail + Vector3(side, 2.3, -0.2), 0.07, 0.06, 7, BuildingParts.OLD_LOG)
	sketch.stick(rail + Vector3(-4.0, 2.15, -0.2), rail + Vector3(4.0, 2.15, -0.2), 0.045, 0.045, 7, BuildingParts.OLD_LOG)
	_target(rail + Vector3(0, 1.4, 0), 3.0)
	BuildingParts.add_mesh(self, sketch)


func _target(at: Vector3, swing: float) -> void:
	var disc := TargetDisc.new()
	disc.position = at
	disc.swing = swing
	disc.hit_ring.connect(func(points: int) -> void:
		if points == 4:
			Lines.say("bow_gold", 2.6)
		else:
			Prompt.tell("%d of 4" % points, 1.4))
	add_child(disc)


func _shoot(crossbow: bool) -> void:
	var skill := Archery.new()
	skill.crossbow = crossbow
	skill.loosed.connect(func(missile: Missile) -> void:
		missile.arrived.connect(func(what: Object, _point: Vector3) -> void:
			if not what is TargetDisc and randf() < 0.35:
				Lines.say("bow_miss", 2.4)))
	player().take_up(skill)


func _smithy() -> void:
	smithy = SmithyPlace.new()
	smithy.position = _shape.on_ground(Vector2(21.0, 10.5))
	add_child(smithy)
	_station(&"smithing", Vector2(18.0, 13.5), 0.0, "Smithy", "Forge a knife", func() -> void:
		var skill := Smithing.new()
		skill.place = smithy
		player().take_up(skill))


func _tavern() -> void:
	var at := Vector2(6.0, 28.0)
	var table: Vector3 = _shape.on_ground(at)
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	for k: int in 4:
		sketch.box(table + Vector3(0, 0.76, -0.33 + k * 0.22), Vector3(5.2, 0.05, 0.21), BuildingParts.shade(BuildingParts.PLANK, _rng))
	for x: float in [-2.2, 2.2]:
		sketch.box(table + Vector3(x, 0.37, 0), Vector3(0.10, 0.74, 0.7), BuildingParts.OLD_LOG)
	BuildingParts.add_box(body, table + Vector3(0, 0.39, 0), Vector3(5.2, 0.78, 0.9))
	StreetProps.barrel(sketch, Transform3D(Basis.IDENTITY, table + Vector3(-3.3, 0, 0.1)), _rng)
	StreetProps.barrel(sketch, Transform3D(Basis.IDENTITY, table + Vector3(-3.6, 0, 0.9)), _rng)
	var x: float = -2.25
	for thing: StringName in Drinking.THINGS:
		var spot := Interactable.new()
		spot.text = Drinking.THINGS[thing].text
		spot.radius = 0.95
		spot.used.connect(_drink.bind(thing))
		add_child(spot)
		spot.position = table + Vector3(x, 0, -0.85)
		var cup: Node3D = Tools.cup()
		cup.position = table + Vector3(x, 0.83, -0.18)
		add_child(cup)
		add_child(Station.write(String(thing), table + Vector3(x, 0.66, -0.46), PI, 0.0024))
		x += 0.75
	BuildingParts.add_mesh(self, sketch)
	_station(&"tavern", at + Vector2(-4.6, -1.2), 180.0, "Vreni's table", "", func() -> void: pass)


func _drink(thing: StringName) -> void:
	var skill := Drinking.new()
	skill.what = thing
	player().take_up(skill)


## No hint while the player already steers, dives or rides.
func only_on_foot(spot: Interactable) -> void:
	get_tree().process_frame.connect(func() -> void:
		var free: bool = player() == null or player().other_way == null
		if free and not spot.enabled:
			spot.start_cooling()
		spot.enabled = free)
