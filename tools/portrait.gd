class_name Portrait
extends RefCounted
## Finds a face in the running game for tools/capture.gd: puts the camera in
## front of the player ("person": -1) or of the n-th nearest person (0, 1, ...). "women": only grown women count.

const EYES_FROM_HEAD := Vector3(0.0, 0.10, 0.0)


static func aim(camera: Camera3D, shot: Dictionary, main: Node) -> void:
	var player: Node3D = main.get_node("Player")
	var people: Array[Figure] = []
	for one: Node in main.find_children("*", "Skeleton3D", true, false):
		var figure := one.get_parent() as Figure
		if figure != null and figure.is_visible_in_tree() and not player.is_ancestor_of(figure) and (not shot.has("women") or (figure.look.woman and figure.look.childlike < 0.5)):
			people.append(figure)
	people.sort_custom(func(a: Figure, b: Figure) -> bool: return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	var who: Figure = null
	if shot.person < 0:
		who = player.find_children("*", "Skeleton3D", true, false)[0].get_parent() as Figure
	elif shot.person < people.size():
		who = people[shot.person]
	if who == null:
		print("no person %s here, only %d" % [shot.person, people.size()])
		return
	var bones := who.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head: Transform3D = bones.global_transform * bones.get_bone_global_pose(FigureRig.HEAD)
	var at: Vector3 = head * EYES_FROM_HEAD + Vector3.DOWN * float(shot.get("lower", 0.0))
	var way: Vector3 = (-who.global_basis.z).normalized().rotated(Vector3.UP, deg_to_rad(shot.get("aside", 20.0)))
	print("person %s: %s, %s, hair %s, %.1f m from the player" % [shot.person, who.look.face, bones.global_position, FigureHead.style_of(who.look), who.global_position.distance_to(player.global_position)])
	camera.fov = shot.get("fov", 22.0)
	camera.look_at_from_position(at + way * float(shot.get("away", 1.7)) + Vector3.UP * 0.05, at)
	camera.make_current()
