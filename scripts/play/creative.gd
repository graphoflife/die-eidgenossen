class_name Creative
extends RefCounted
## Creative mode: gives the player any vehicle, skis, sledge, wings or tool, at once and wherever
## they are. No story asks for it, nothing is used up. CreativePage shows the list.
##
##     Creative.give(player, &"helicopter")

const VEHICLES: Array[StringName] = [&"car", &"murmeli", &"helicopter", &"jet", &"aeroplane", &"horse", &"motor_boat", &"rowing_boat"]
## Games in a vehicle: they come with it.
const GAMES: Array[StringName] = [&"way_game"]
const WORN: Array[StringName] = [&"skis", &"old_skis", &"sledge", &"wingsuit", &"parachute"]
const WEAPONS: Array[StringName] = [&"fist", &"sword", &"two_hander", &"halberd", &"spear", &"dagger", &"cudgel", &"bow", &"crossbow", &"bomb", &"boomerang"]
const TOOLS: Array[StringName] = [&"axe", &"pickaxe", &"hook", &"hoist", &"rod", &"lantern", &"plank", &"fife", &"truempi", &"oergeli", &"alphorn"]
const INSTRUMENTS: Array[StringName] = [&"fife", &"truempi", &"oergeli", &"alphorn"]
## Buttons to show afterwards, from data/howto.
const CARDS: Dictionary = {&"car": &"driving", &"murmeli": &"driving_new", &"helicopter": &"helicopter", &"jet": &"jet", &"way_game": &"way_game", &"aeroplane": &"aeroplane", &"horse": &"riding", &"motor_boat": &"boating",
		&"skis": &"sliding", &"old_skis": &"sliding", &"sledge": &"sliding", &"wingsuit": &"wingsuit", &"rod": &"fishing"}

## Wings begin so high above the head, and the parachute, metres.
const WINGS_FROM: float = 320.0
const CHUTE_FROM: float = 140.0
const WINGS_SPEED: float = 24.0
## Whoever is higher than this over the ground comes down first, metres.
const STANDS_WITHIN: float = 1.5
const TOO_DEEP: float = 0.9


## The skis, sledge, wings, saddle or seat that the page gave last.
static var _given: OtherWay


## Skis from the page stay on, whatever lane of the lab one glides over.
static func is_from_page(way: OtherWay) -> bool:
	return way != null and is_instance_valid(_given) and way == _given


## Its word in data/words/.
static func title(id: StringName) -> String:
	if id in INSTRUMENTS:
		return "instrument.%s" % id
	return String(Gear.info(id).name) if Gear.INFO.has(id) else "creative.%s" % id


## False when it cannot be done here; the player has been told why.
static func give(player: Player, id: StringName) -> bool:
	if id == &"way_game":
		# Whoever flies already plays it in what they sit in.
		if player.other_way is Piloting:
			(player.other_way as Piloting).game.begin.call_deferred()
			return true
		WayGame.is_asked_for = WayRun.now == null
		return give(player, &"jet")
	if id in VEHICLES:
		_leave(player)
		var came: bool = Summon.put(player, id, true)
		if came:
			_given = player.other_way
			_hint(id)
		return came
	if id in [&"wingsuit", &"parachute"]:
		return _fly(player, id)
	if not _stand(player, id in WORN):
		return false
	if id in WORN:
		_wear(player, id)
	elif Gear.INFO.has(id):
		_draw(player, id)
	elif id == &"rod":
		player.take_up(QuickFishing.usual())
	elif id in INSTRUMENTS:
		player.take_up(Playing.new(id))
	else:
		_hand_over(player, id)
	_hint(id)
	return true


static func _hint(id: StringName) -> void:
	var card: Dictionary = HowTo.find(CARDS.get(id, &""))
	if card.is_empty():
		Prompt.hints([])
		return
	var keys: Array = HowTo.pairs(card)
	if id == &"sledge":
		# There the button only means: jump on.
		keys = keys.filter(func(pair: Array) -> bool: return not (pair[0] as Array).has(&"jump"))
	Prompt.hints(keys, 9.0)


## What one sat in up in the air is gone; on the ground it stays standing.
static func _leave(player: Player) -> void:
	var flown: Vehicle = (player.other_way as Driving).what if player.other_way is Driving else null
	player.put_away()
	if player.get("_boat") != null:
		# Out of the rowing boat, which stays where it floats.
		player.put_at(player.global_position)
	if player.other_way != null:
		player.on_foot()
	if flown != null and flown.flying:
		flown.queue_free()


## On the own feet, on firm ground: out of the saddle, down from the sky.
static func _stand(player: Player, on_land: bool) -> bool:
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = player.global_position
	if on_land and shape.water_level_at(at.x, at.z) - shape.height_at(at.x, at.z) > TOO_DEEP and at.y < shape.water_level_at(at.x, at.z) + STANDS_WITHIN:
		Prompt.tell("creative.not_in_water", 2.5)
		return false
	_leave(player)
	if player.is_on_floor():
		return true
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 3000.0, player.collision_mask, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	var floor_at: float = hit.position.y if not hit.is_empty() else shape.height_at(at.x, at.z)
	if at.y - floor_at > STANDS_WITHIN:
		if shape.water_level_at(at.x, at.z) > floor_at + TOO_DEEP and on_land:
			Prompt.tell("creative.not_in_water", 2.5)
			return false
		player.put_at(Vector3(at.x, floor_at + 0.05, at.z))
	return true


static func _wear(player: Player, id: StringName) -> void:
	var way: OtherWay
	match id:
		&"skis":
			way = AlpineSkiing.new(false, SkiOutfit.Kind.JACKET)
		&"old_skis":
			way = Skiing.new()
		_:
			way = Sledging.new(HornSledge.new(HornSledge.Load.EMPTY))
	SkiSnow.everywhere = true
	way.tree_exited.connect(func() -> void: SkiSnow.everywhere = _on_magic_snow(player, way))
	player.go_by(way)
	_given = way


## Skis changed for a sledge: the snow stays.
static func _on_magic_snow(player: Player, but: OtherWay) -> bool:
	if not is_instance_valid(player) or player.other_way == but:
		return false
	return player.other_way is AlpineSkiing or player.other_way is Skiing or player.other_way is Sledging


static func _fly(player: Player, id: StringName) -> bool:
	if (player.get_node("Survival") as Survival).inside > 0.5:
		Prompt.tell("creative.not_inside", 2.5)
		return false
	_leave(player)
	var ahead: Vector3 = -player.get_viewport().get_camera_3d().global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized() if Vector2(ahead.x, ahead.z).length() > 0.01 else Vector3.FORWARD
	var hangs: bool = id == &"parachute"
	player.put_at(player.global_position + Vector3.UP * (CHUTE_FROM if hangs else WINGS_FROM), atan2(-ahead.x, -ahead.z))
	player.velocity = ahead * WINGS_SPEED
	_given = WingSuit.new(WingSuit.Kind.GLIDE, WingSuit.State.HANGS if hangs else WingSuit.State.FLIES)
	player.go_by(_given)
	_hint(id)
	return true


static func _draw(player: Player, id: StringName) -> void:
	var gear: Gear = player.gear
	if id not in gear.owned:
		gear.owned.append(id)
		gear.changed.emit()
	gear.sheathe()
	gear.choose(id)
	gear.draw()


## Things that are carried and laid down.
static func _hand_over(player: Player, id: StringName) -> void:
	var thing: Carried
	if id == &"lantern":
		thing = Lantern.new()
	else:
		thing = Plank.new()
	player.put_away()
	player.get_parent().add_child(thing)
	var ahead: Vector3 = -(player.get_node(^"Body") as Node3D).global_basis.z
	thing.global_position = player.global_position + ahead * 0.8 + Vector3.UP * 0.9
	player.hands.take(thing)
