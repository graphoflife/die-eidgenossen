class_name HuntSense
extends Surroundings
## What an animal that is hunted knows of the hunter: scent on the wind,
## steps, and movement in front of its eyes. All three fade with distance.

## So far the wind carries the smell of a man, metres, and how wide it spreads.
@export var scent_reach: float = 58.0
@export var scent_spread: float = 0.34
## Around him it hangs in the air on every side.
@export var scent_near: float = 7.0
## Metres at which steps are heard: sneaking, walking, running.
@export var heard := Vector3(4.5, 42.0, 56.0)
## Metres at which a moving man is seen: upright, sneaking.
@export var seen := Vector2(44.0, 18.0)
## Share of that for someone who does not move.
@export var seen_still: float = 0.22
## Below this wind the scent only hangs around, m/s.
@export var calm_wind: float = 0.4

## Set by the hunter each frame.
var sneaking: bool = false
## A noise of its own, like spanning the crossbow: how far it is heard, metres.
var noise: float = 0.0
## The animal that asks just now is on the run, or how uneasy it is.
var running: bool = false
var uneasy: float = 0.0


func _init() -> void:
	_query.collision_mask = 1


## Animals of this hunt ask with their own unease, not by a fixed distance.
func danger(at: Vector3, shyness: float) -> bool:
	if running:
		return at.distance_to(person) < shyness * 1.4
	return uneasy > 0.35


func scent_at(at: Vector3) -> float:
	var way := Vector2(at.x - person.x, at.z - person.z)
	var hangs: float = clampf(1.0 - way.length() / scent_near, 0.0, 1.0)
	var speed: float = Weather.wind.length()
	if speed < calm_wind:
		return clampf(1.0 - way.length() / (scent_near * 1.8), 0.0, 1.0)
	var wind: Vector2 = Weather.wind / speed
	var along: float = way.dot(wind)
	if along <= 0.0:
		return hangs * 0.5
	var across: float = absf(way.cross(wind)) / (2.0 + along * scent_spread)
	return maxf(hangs, clampf(1.0 - along / scent_reach, 0.0, 1.0) * clampf(1.4 - across * 1.4, 0.0, 1.0))


func noise_at(at: Vector3) -> float:
	var far: float = heard.x * smoothstep(0.1, 0.8, person_speed) if sneaking else (lerpf(0.0, heard.y, smoothstep(0.3, 2.4, person_speed)) if person_speed < 3.2 else lerpf(heard.y, heard.z, smoothstep(3.2, 5.2, person_speed)))
	far = maxf(far, noise)
	# Wind and rain drown small sounds.
	far *= 1.0 - clampf(Weather.wind.length() * 0.035 + Weather.current.precipitation * 0.35, 0.0, 0.6)
	return clampf(1.0 - at.distance_to(person) / maxf(far, 0.01), 0.0, 1.0)


## eyes: how much of the circle it overlooks, as the cosine to its rear;
## head_down: it feeds and looks at the grass.
func sight_from(at: Vector3, ahead_of_it: Vector3, height: float, eyes: float, head_down: bool) -> float:
	var way: Vector3 = person - at
	var far: float = way.length()
	var reach: float = seen.y if sneaking else seen.x
	reach *= lerpf(seen_still, 1.0, smoothstep(0.15, 0.9, person_speed)) * (0.42 if head_down else 1.0)
	if far > reach or ahead_of_it.dot(way / maxf(far, 0.01)) < eyes:
		return 0.0
	if not is_open(at + Vector3.UP * height, person + Vector3.UP * (0.85 if sneaking else 1.5)):
		return 0.0
	return clampf(1.0 - far / reach, 0.0, 1.0)
