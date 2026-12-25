class_name TrayLoad
extends RefCounted
## What stands on a tray and wants to slide. Only numbers: x to the right,
## y towards the bearer, metres from the middle. The tray leans, the things
## answer a little later: first they clink, then slide, then tip over the rim.

signal clinked(speed: float)
signal knocked_rim(speed: float)
signal teetered(piece: Piece)
## Was nearly gone and stands again.
signal saved(piece: Piece)
signal fell(piece: Piece)

const GRAVITY: float = 9.8


class Piece:
	var thing: Carried
	var at := Vector2.ZERO
	var speed := Vector2.ZERO
	var size: float = 0.07
	## 0 = stands, 1 = falls over the rim.
	var over: float = 0.0
	## Highest value of `over` since it last stood.
	var worst: float = 0.0


## So much pull a standing thing bears, and a sliding one is braked by, m/s².
var grip: float = 1.9
var brake: float = 1.25
## At the rim: pull that a thing bears, and how fast it tips for each m/s² more.
var rim_holds: float = 1.7
var tips: float = 0.95
var rights_itself: float = 1.9
## Faster than this against the rim it begins to tip at once, m/s.
var hop: float = 0.42
var radius: float = 0.29

var pieces: Array[Piece] = []


func add(thing: Carried, at: Vector2) -> Piece:
	var piece := Piece.new()
	piece.thing = thing
	piece.size = thing.footprint()
	piece.at = at.limit_length(radius - piece.size)
	pieces.append(piece)
	return piece


## The emptiest spot, the middle first; INF = the tray is full.
func free_spot(size: float) -> Vector2:
	var best := Vector2.INF
	var most: float = size * 0.97
	for ring: float in [0.0, 0.13, 0.19, radius - size]:
		if ring > radius - size:
			continue
		for i: int in (1 if ring == 0.0 else 16):
			var spot: Vector2 = Vector2.from_angle(TAU * i / 16.0) * ring
			var room: float = INF
			for one: Piece in pieces:
				room = minf(room, one.at.distance_to(spot) - one.size)
			# Rather close to the middle than far from the others.
			if room >= size * 0.97 and minf(room, size * 1.15) - ring * 0.25 > most - 0.1:
				most = minf(room, size * 1.15) - ring * 0.25 + 0.1
				best = spot
	return best


## Where the weight lies, 0 = in the middle, 1 = at the rim.
func off_balance() -> Vector2:
	var sum := Vector2.ZERO
	for one: Piece in pieces:
		sum += one.at * one.thing.weight
	return sum / (radius * maxf(pieces.size(), 3.0))


## 0-1: how near the worst one is to falling.
func danger() -> float:
	var most: float = 0.0
	for one: Piece in pieces:
		most = maxf(most, maxf(one.over, 0.35 * smoothstep(0.1, 0.5, one.speed.length())))
	return most


func sliding() -> float:
	var most: float = 0.0
	for one: Piece in pieces:
		most = maxf(most, one.speed.length())
	return most


## lean: how the tray is tilted, radians, towards the lower side. push: what the
## movement of the body does to everything on it, m/s².
func step(delta: float, lean: Vector2, push: Vector2) -> void:
	var pull: Vector2 = lean * GRAVITY + push
	for one: Piece in pieces:
		if one.speed.length() < 0.012 and pull.length() < grip:
			one.speed = Vector2.ZERO
		else:
			one.speed = (one.speed + pull * delta).move_toward(Vector2.ZERO, brake * delta)
			one.at += one.speed * delta
	_meet()
	for one: Piece in pieces.duplicate():
		_at_rim(one, pull, delta)


func _meet() -> void:
	for i: int in pieces.size():
		for k: int in i:
			var a: Piece = pieces[i]
			var b: Piece = pieces[k]
			var way: Vector2 = b.at - a.at
			var gap: float = way.length() - a.size - b.size
			if gap >= 0.0:
				continue
			way = way.normalized() if way != Vector2.ZERO else Vector2.RIGHT
			a.at += way * gap * 0.5
			b.at -= way * gap * 0.5
			var close: float = (a.speed - b.speed).dot(way)
			if close <= 0.0:
				continue
			a.speed -= way * close * 0.58
			b.speed += way * close * 0.58
			if close > 0.05:
				clinked.emit(close)


func _at_rim(one: Piece, pull: Vector2, delta: float) -> void:
	var edge: float = radius - one.size
	var out: Vector2 = one.at.normalized()
	var outward: float = 0.0
	if one.at.length() >= edge - 0.001:
		one.at = out * edge
		var speed: float = one.speed.dot(out)
		if speed > 0.0:
			one.speed -= out * speed
			if speed > 0.08:
				knocked_rim.emit(speed)
			if speed > hop:
				one.over += minf((speed - hop) * 1.1, 0.45)
		outward = pull.dot(out) - rim_holds
	var before: float = one.worst
	if outward > 0.0:
		one.over += outward * tips * delta
	else:
		one.over = maxf(one.over - rights_itself * delta, 0.0)
	one.worst = maxf(one.worst, one.over)
	if before < 0.3 and one.worst >= 0.3:
		teetered.emit(one)
	if one.over <= 0.0:
		if one.worst > 0.55:
			saved.emit(one)
		one.worst = 0.0
	elif one.over >= 1.0:
		pieces.erase(one)
		fell.emit(one)
