class_name ComesAlong
extends RefCounted
## Whoever walks from one place into the next stays the same, with all that belongs to them:
## what they ride or hold and what lies in the scene beside them. So nothing can be forgotten.
##
## A part that remembers the land or a spot in the world has a method
##     land_changed(by: Vector3)
## It is called when other land holds from now on (WorldStream.land_now()) and all numbers of the
## world have grown by `by`; the player and the camera stand right already.
## A part that marks something in each new place has place_changed().
## Things in the scene that shall come too are in the group GROUP. What one rides or steers says
## OtherWay.carries(); one's own horse, car and craft come along when they are near. All of
## these have shift(by) and move themselves.

const GROUP: StringName = &"comes_along"
## Their own horse or car farther away than this is left behind: the whistle brings another one.
const NEAR: float = 120.0
const CRAFT_NEAR: float = 400.0


## All of it beside the player, in the scene of the place.
static func of(player: Player) -> Array[Node]:
	var found: Array[Node] = []
	for one: Node in [player.other_way, player.skill, player.hands.things[0], player.hands.things[1]]:
		if is_instance_valid(one) and one.is_inside_tree() and not player.is_ancestor_of(one):
			found.append(one)
	for one: Node in player.get_tree().get_nodes_in_group(GROUP):
		if one.get_parent() == player.get_parent() and not one in found:
			found.append(one)
	for one: Node3D in rides(player):
		if not one in found:
			found.append(one)
	return found


## Horse, vehicles, sledge: ridden, or their own and near.
static func rides(player: Player) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if player.other_way != null:
		found.append_array(player.other_way.carries())
	var own: Array[Array] = [[OwnHorse.of(player).horse, NEAR], [OwnCar.of(player).car, NEAR]]
	for one: OwnCraft in OwnCraft.all(player):
		own.append([one.craft, CRAFT_NEAR])
	for one: Array in own:
		if is_instance_valid(one[0]) and not one[0] in found and (one[0] as Node3D).is_inside_tree() \
				and (one[0] as Node3D).global_position.distance_to(player.global_position) < one[1]:
			found.append(one[0])
	return found


static func tell(player: Player, by: Vector3) -> void:
	var all: Array[Node] = [player]
	all.append_array(of(player))
	for one: Node3D in rides(player):
		if by != Vector3.ZERO and one.has_method(&"shift"):
			one.call(&"shift", by)
	for one: Node in all:
		one.propagate_call(&"land_changed", [by])
		Smooth.jump(one)


## Into the next place, without a break in what is heard. They stay awake there while the place still sleeps.
static func move(player: Player, to: Node) -> Array[Node]:
	var all: Array[Node] = [player]
	all.append_array(of(player))
	var sounds: Dictionary[Node, float] = {}
	for one: Node in all:
		for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
			for sound: Node in one.find_children("*", kind, true, false):
				if sound.get(&"playing"):
					sounds[sound] = sound.call(&"get_playback_position")
	for one: Node in all:
		one.reparent(to)
		one.process_mode = Node.PROCESS_MODE_PAUSABLE
	for sound: Node in sounds:
		sound.call(&"play", sounds[sound])
	return all
