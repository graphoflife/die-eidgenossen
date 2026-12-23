class_name Raptors
extends SkyCirclers
## Eagle, vulture and buzzard: they wind upwards in the warm air and glide off
## to the next slope. Now and then crows chase them, screaming.

## The looks up to this number are the bird of prey; the rest are the birds
## that mob it, those of the valley first, those of the heights second.
@export var own_looks: int = 1
## Share of the groups that are being mobbed.
@export var mobbed: float = 0.35
## Seconds the others keep at it, and until they come back.
@export var mob_time: float = 26.0
@export var mob_pause: float = 34.0
## Above this height ravens do it instead of crows, metres above the sea.
@export var ravens_from: float = 1400.0
@export var mob_pace: float = 11.5
## Seconds for the way up through the warm air.
@export var climb_time: float = 75.0


func settle(animal: Animal, number: int) -> void:
	super(animal, number)
	if number == 0:
		animal.skin = randi() % own_looks
		animal.group.age = randf() * mob_time
		return
	var crow_look: int = own_looks
	var raven_look: int = mini(own_looks + 1, _models.size() - 1)
	animal.skin = raven_look if sense.shape.sea_height(animal.group.home.y) > ravens_from else crow_look
	animal.size = randf_range(0.95, 1.05)
	var prey: Animal = animal.group.members[0]
	animal.at = prey.at + Vector3(randf_range(-6, 6), randf_range(2, 5), randf_range(-6, 6))
	animal.at.y = maxf(animal.at.y, ground_at(animal.at) + least_clearance)
	animal.velocity = prey.ahead() * mob_pace
	animal.gone = animal.gone or prey.gone or prey.luck > mobbed


func act(animal: Animal, delta: float) -> void:
	var group: LifeGroup = animal.group
	var prey: Animal = group.members[0]
	if animal != prey and animal.skin >= own_looks:
		_mob(animal, prey, delta)
		return
	if animal.skin >= own_looks:
		# The big one is gone; the others fly home.
		animal.leaving = true
		_mob(animal, animal, delta)
		return
	# Up in the warm air, then a long glide down to the next.
	var share: float = fposmod(animal.clock / climb_time + animal.luck, 1.0)
	animal.goal.y = lerpf(high_min, high_max, smoothstep(0.0, 0.8, share) * smoothstep(1.0, 0.86, share)) if not animal.leaving else animal.goal.y
	super(animal, delta)
	if group.members.size() > 1 and _is_mobbed(group):
		# It rolls away from the attacks and beats its wings.
		animal.roll += 0.35 * sin(animal.clock * 2.3)
		animal.limb = animal.ease_to(animal.limb, 0.4, 3.0, delta)


func _is_mobbed(group: LifeGroup) -> bool:
	return fposmod(group.age, mob_time + mob_pause) < mob_time


## Dives at the big bird from above, and falls back again.
func _mob(animal: Animal, prey: Animal, delta: float) -> void:
	var t: float = animal.clock * 0.9 + animal.luck * TAU
	var wish: Vector3
	var speed: float = mob_pace
	if animal.leaving:
		wish = animal.at + animal.ahead() * 30.0 + Vector3.UP * 4.0
		animal.gone = animal.at.distance_to(sense.eye) > unseen_from or sense.hidden(animal.at, 1.0)
	elif _is_mobbed(animal.group):
		var dive: float = maxf(sin(t), 0.0)
		wish = prey.at - prey.ahead() * lerpf(7.0, 0.8, dive) + Vector3(cos(t * 0.7) * 3.5, lerpf(4.5, 1.1, dive), sin(t * 0.6) * 3.5) + prey.ahead() * pace * 0.4
		if randf() < delta * 0.25:
			say(&"raven" if animal.skin > own_looks else &"crow", 2, animal.at, 1.0)
	else:
		# A rest: they follow at a distance.
		wish = prey.at + Vector3(cos(t * 0.3) * 22.0, -6.0, sin(t * 0.3) * 22.0)
		speed = mob_pace * 0.75
	var there: Vector3 = wish - animal.at
	var pull: Vector3 = there.limit_length(speed)
	if there.length() < 3.0:
		pull += prey.ahead() * pace
	animal.velocity = animal.velocity.lerp(pull.limit_length(speed), 1.0 - exp(-1.8 * delta))
	if animal.velocity.length() < 3.0:
		animal.velocity = animal.ahead() * 3.0
	var next: Vector3 = animal.at + animal.velocity * delta
	next.y = maxf(next.y, ground_at(next) + least_clearance)
	animal.at = next
	var before: float = animal.yaw
	animal.yaw = lerp_angle(animal.yaw, atan2(-animal.velocity.x, -animal.velocity.z), 1.0 - exp(-5.0 * delta))
	animal.roll = animal.ease_to(animal.roll, clampf(angle_difference(before, animal.yaw) / maxf(delta, 0.001) * 0.3, -0.9, 0.9), 5.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, clampf(animal.velocity.y / 10.0, -0.6, 0.6), 5.0, delta)
	animal.limb = animal.ease_to(animal.limb, 0.65 if animal.velocity.y > -1.5 else 0.1, 6.0, delta)
	animal.fold = 0.0
	animal.nod = 0.2
