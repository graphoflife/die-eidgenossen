class_name SkiRun
extends RefCounted
## The mechanics of modern skis, without figure, sound or keys, so that it can
## be tested alone. A body of one mass stands on a springy leg on two skis.
##  - The pressure N on the snow comes out of the leg: a crest takes it away,
##    a hollow and a landing add to it. All grip is a share of N.
##  - The edge angle bends the way. A ski on edge runs a circle not tighter than
##    sidecut * cos(edge); the body must lean against the pull, so the side
##    force is at most N * tan(edge). (Jentschura and Fahrbach, "Physics of
##    Skiing", arXiv physics/0310086; Komissarov, arXiv 1812.02539.)
##  - Above what the snow bears the edge chatters, then slips: the skis stand
##    across, hold less and brake.
##  - Air drag per mass from drag areas 0.23 m2 (tuck) and 0.66 m2 (upright)
##    (wind tunnel, Applied Sciences 2022, doaj 6ba38d1a...) for 92 kg.
## Metres, seconds, radians. No node, no scene.

const G: float = 9.81
const STEP: float = 1.0 / 240.0

# What the ski is. Race: long radius, much edge. Free: short radius, forgiving.
var sidecut: float = 38.0
var most_edge: float = deg_to_rad(61.0)
## Higher = the edge follows the hand quicker, per second.
var edge_speed: float = 10.0
## Share of the snow's hold that this ski and skier reach.
var skill: float = 1.0
var drag_upright: float = 0.0041
var drag_tuck: float = 0.0013

# The leg: metres and per mass.
var leg: float = 0.80
var leg_reach: float = 0.93
var leg_least: float = 0.36
var stiff: float = 185.0
var damp: float = 20.0
var strongest: float = 46.0
var hop: float = 2.6
## Landing harder than this throws the skier, m/s into the snow.
var hard_landing: float = 9.0
var hits_from: float = 3.4
## Load of the edge at which it starts to chatter.
var chatters_from: float = 0.80

# What the hands want, -1 to 1 and 0 to 1.
var steer: float = 0.0
var want_tuck: float = 0.0
var want_brake: float = 0.0
var want_push: float = 0.0
## Legs pulled up: over an edge without flying.
var absorb: bool = false

# Where it is.
var body := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw: float = 0.0
var edge: float = 0.0
var tuck: float = 0.0
## Angle between skis and way, positive = skis point further right.
var slip: float = 0.0
var flying: bool = false
var air_time: float = 0.0
## Metres from the snow to the middle of the body, along the normal.
var height: float = 0.8
var normal := Vector3.UP
var ground: float = 0.0
## Pressure, 1 = own weight; smoothed for pose and sound.
var pressure: float = 1.0
## Side force over what the snow bears: 1 = the limit.
var strain: float = 0.0
## 0 = holds, 1 = has broken out.
var skidding: float = 0.0
## 0-1, trembling of the edge shortly before.
var chatter: float = 0.0
## Side force over pressure, smoothed: how far the body really leans.
var tilt: float = 0.0
var balance: float = 1.0
var snow := SkiSnow.new()
## Rhythm of the skating steps.
var beat: float = 0.0
var pushing: float = 0.0
var climbing: float = 0.0
## Hardest blow of the last landing and time in the air, read by the owner, m/s.
var landed: float = -1.0
var last_air: float = 0.0
var last_leap: float = 0.0
var fell: bool = false

## (x, z) -> height. Set by the owner: land, and bridges over it.
var height_of: Callable

var _overload: float = 0.0
var _rest: float = 0.0
var _time: float = 0.0
var _left_at := Vector3.ZERO
var _force: float = 0.0
## A leap under way, 0-1.
var _spring: float = 0.0


## Puts the skier on the snow.
func place(at: Vector3, p_yaw: float, v := Vector3.ZERO) -> void:
	yaw = p_yaw
	velocity = v
	body = at
	edge = 0.0
	slip = 0.0
	skidding = 0.0
	flying = false
	balance = 1.0
	fell = false
	_overload = 0.0
	_spring = 0.0
	_feel()
	height = leg - G / stiff
	body.y = ground + height / normal.y
	velocity -= normal * velocity.dot(normal)
	snow.feel(body, 1.0)


## The numbers of the world have changed, the ride goes on.
func shift(by: Vector3) -> void:
	body += by
	_left_at += by
	ground += by.y


func feet() -> Vector3:
	return Vector3(body.x, maxf(ground, body.y - leg_now() / maxf(normal.y, 0.5)), body.z)


func leg_now() -> float:
	return 0.60 if absorb else 0.86


func speed() -> float:
	return velocity.length()


func advance(delta: float) -> void:
	var steps: int = clampi(ceili(delta / STEP), 1, 40)
	for i: int in steps:
		_step(delta / steps)
		if fell:
			return


## The skis bridge small holes: three points along them, two across.
func _feel() -> void:
	const HALF: float = 0.85
	const SIDE: float = 0.55
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var a: float = height_of.call(body.x + ahead.x * HALF, body.z + ahead.y * HALF)
	var b: float = height_of.call(body.x - ahead.x * HALF, body.z - ahead.y * HALF)
	var m: float = height_of.call(body.x, body.z)
	var r: float = height_of.call(body.x - ahead.y * SIDE, body.z + ahead.x * SIDE)
	var l: float = height_of.call(body.x + ahead.y * SIDE, body.z - ahead.x * SIDE)
	ground = (a + b + m * 2.0) * 0.25
	var along: float = (a - b) / (2.0 * HALF)
	var across: float = (r - l) / (2.0 * SIDE)
	# Ahead is (ahead.x, ahead.y), right is (-ahead.y, ahead.x) in x and z.
	var dx: float = along * ahead.x - across * ahead.y
	var dz: float = along * ahead.y + across * ahead.x
	normal = Vector3(-dx, 1.0, -dz).normalized()


func _step(dt: float) -> void:
	_time += dt
	_feel()
	height = (body.y - ground) * normal.y
	_hands(dt)
	if height > leg_reach + (0.0 if flying else 0.03) or flying and height > leg_now():
		_fly(dt)
		return
	if flying:
		_come_down()
		if fell:
			return
	snow.feel(body, 1.0 - exp(-dt * maxf(velocity.length(), 3.0) / 1.6))
	_ride(dt)


func _hands(dt: float) -> void:
	var fast: float = velocity.length()
	tuck = move_toward(tuck, want_tuck * (1.0 - want_brake), dt * (2.6 if want_tuck > tuck else 4.5))
	# Quick legs at once, but a body in a crouch or at great speed has more to move.
	var quick: float = edge_speed * lerpf(1.0, 0.55, tuck) * lerpf(1.0, 0.80, smoothstep(12.0, 34.0, fast))
	# The bent ski springs back and throws the skier over to the other side.
	if signf(steer) != signf(edge) and not flying:
		quick *= 1.0 + 0.45 * clampf(pressure - 1.0, 0.0, 1.0)
	var most: float = most_edge * lerpf(1.0, 0.72, tuck)
	edge = lerpf(edge, signf(steer) * pow(absf(steer), 1.25) * most, 1.0 - exp(-quick * dt))


func _ride(dt: float) -> void:
	# The leg pushes the body off the snow.
	var into: float = velocity.dot(normal)
	var want: float = 0.46 if absorb else lerpf(leg, 0.66, tuck)
	var k: float = stiff * (0.35 if absorb else 1.0)
	_rest = lerpf(_rest, want + G * normal.y / k, 1.0 - exp(-14.0 * dt)) if _rest > 0.0 else want + G * normal.y / k
	var push: float = clampf(k * (_rest - height) - damp * (0.5 if absorb else 1.0) * into, 0.0, strongest)
	if _spring > 0.0:
		# Straight legs with all their strength until the body rises quickly enough.
		push = G * normal.y + (36.0 * _spring if into < hop * _spring else 0.0)
	# Ruts and hard bumps beat against the skis.
	var beats: float = snow.rough * smoothstep(3.0, 22.0, velocity.length())
	var bump: float = sin(body.x * 2.9 + body.z * 1.1) * sin(body.z * 2.3 - body.x * 0.7)
	push *= 1.0 + 0.42 * beats * bump
	pressure = lerpf(pressure, push / G, 1.0 - exp(-24.0 * dt))

	var v: Vector3 = velocity - normal * into
	var fast: float = v.length()
	var heading := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var ahead: Vector3 = v / fast if fast > 0.6 else (heading - normal * heading.dot(normal)).normalized()
	var right: Vector3 = ahead.cross(normal)
	var pull: Vector3 = Vector3.DOWN * G
	pull -= normal * pull.dot(normal)
	var pull_side: float = pull.dot(right)
	var walks: float = smoothstep(4.0, 1.6, fast)

	# --- the way the edges want to go
	var lean: float = tan(absf(edge)) * signf(edge)
	var tightest: float = fast * fast / (sidecut * maxf(cos(edge), 0.3))
	# Skis that are set across a little turn tighter than their shape, but not for nothing.
	var pivot: float = lerpf(1.0, 2.4, maxf(want_brake, smoothstep(13.0, 5.0, fast) * 0.7))
	var bend: float = clampf(lean * maxf(push, G * 0.35), -tightest * pivot, tightest * pivot)
	# Flat skis turn towards the valley by themselves.
	bend += pull_side * 0.30 * (1.0 - smoothstep(0.05, 0.30, absf(edge))) * (1.0 - want_brake) * smoothstep(0.8, 4.0, fast)
	var need: float = bend - pull_side
	var bears: float = maxf(push * snow.hold * skill * (1.0 + 0.16 * beats * bump), 0.05)
	strain = lerpf(strain, absf(need) / bears, 1.0 - exp(-30.0 * dt))
	chatter = smoothstep(chatters_from, 1.05, strain) * smoothstep(4.0, 9.0, fast)

	# --- hold or slip
	if strain > 1.0 and fast > 4.0:
		_overload += dt * clampf((strain - 1.0) * 3.0 + 0.5, 0.5, 3.0)
	else:
		_overload = maxf(_overload - dt * 1.6, 0.0)
	if skidding < 0.5 and _overload > snow.late:
		skidding = 1.0
	elif skidding >= 0.5 and strain < 0.78:
		skidding = 0.0
		_overload = 0.0
	var broken: float = 1.0 if skidding >= 0.5 else 0.0
	var side: float = clampf(need, -bears * lerpf(1.0, 0.60, broken), bears * lerpf(1.0, 0.60, broken))
	var side_way: float = signf(edge) if absf(edge) > 0.02 else signf(steer) if absf(steer) > 0.1 else signf(-pull_side) if absf(pull_side) > 0.4 else 1.0
	var across: float = side_way * maxf(deg_to_rad(38.0) * broken * smoothstep(4.0, 14.0, fast), want_brake * deg_to_rad(78.0) * smoothstep(0.4, 5.0, fast))
	slip = lerpf(slip, across, 1.0 - exp(-(9.0 if absf(across) > absf(slip) else 6.0) * dt))
	_force = lerpf(_force, side / maxf(push, 1.5), 1.0 - exp(-11.0 * dt))
	tilt = _force

	# --- along the way
	var along: float = pull.dot(ahead)
	var holds: float = snow.glide * push
	# A bent ski digs in a little; one near its limit more.
	holds += push * (0.010 * absf(side) / G + 0.030 * chatter)
	holds += push * snow.brake * absf(sin(slip)) * lerpf(1.0, 0.85, broken)
	# Snow plough for slow going.
	holds += want_brake * push * 0.40 * smoothstep(6.0, 2.0, fast)
	holds += fast * fast * lerpf(drag_upright, drag_tuck, tuck) * (1.0 + 0.10 * absf(edge))
	along += _push_on(dt, fast, ahead)
	var now: float = fast + along * dt
	now = maxf(now - holds * dt, 0.0) if now > 0.0 else minf(now + holds * dt, 0.0)
	if fast < 1.2 and want_push < 0.1:
		# Skis across the slope: standing still is easy.
		now = move_toward(now, 0.0, (absf(pull.dot(ahead)) * 0.9 + 0.4) * dt) if want_brake > 0.1 or absf(pull.dot(ahead)) < 0.45 else now
	if now < 0.0:
		now = move_toward(now, 0.0, 14.0 * dt)

	var turned: Vector3 = ahead * now + right * (side + pull_side) * dt
	if turned.length() > 0.01 and now > 0.0:
		turned = turned.normalized() * absf(now)
	if fast < 0.9 and now >= 0.0:
		turned = ahead * now
	# Small steps turn the skis when nothing else does.
	var steps: float = steer * 1.9 * walks
	if walks > 0.0 and fast > 0.6:
		turned = turned.rotated(normal, -steps * dt)
	velocity = turned + normal * (into + (push - G * normal.y) * dt)
	body += velocity * dt
	_keep_above()

	var way: Vector3 = velocity
	if Vector2(way.x, way.z).length() > 0.7:
		yaw = lerp_angle(yaw, atan2(-way.x, -way.z) - slip, 1.0 - exp(-26.0 * dt))
	else:
		yaw = wrapf(yaw - steps * dt, -PI, PI)
	_keep_balance(dt, fast, broken)


## Skating and poles on the flat, herringbone uphill; nothing at speed.
func _push_on(dt: float, fast: float, ahead: Vector3) -> float:
	var wants: float = want_push * smoothstep(7.5, 5.5, fast) * (1.0 - want_brake)
	var rise: float = maxf(ahead.y, 0.0)
	pushing = move_toward(pushing, wants, dt * 4.0)
	climbing = move_toward(climbing, smoothstep(0.10, 0.20, rise) * wants, dt * 4.0)
	if pushing < 0.02:
		return 0.0
	beat += dt * TAU / lerpf(1.05, 0.72, climbing)
	var stroke: float = 0.35 + 1.3 * pow(maxf(sin(beat), 0.0), 2.0)
	return pushing * (2.7 * stroke * (1.0 - climbing) + climbing * (G * rise + 2.0 * (1.5 - fast) + 0.6)) * (1.0 if rise < 0.55 else 0.0)


func _keep_above() -> void:
	var h: float = height_of.call(body.x, body.z)
	var lowest: float = h + leg_least / normal.y
	if body.y < lowest:
		body.y = lowest
		var into: float = velocity.dot(normal)
		if into < 0.0:
			velocity -= normal * into


func _fly(dt: float) -> void:
	if not flying:
		flying = true
		_spring = 0.0
		air_time = 0.0
		_left_at = body
	air_time += dt
	var fast: float = velocity.length()
	velocity += Vector3.DOWN * G * dt
	velocity -= velocity * fast * lerpf(drag_upright, drag_tuck, tuck) * 1.1 * dt
	# A little steering with body and arms.
	var flat := Vector2(velocity.x, velocity.z).rotated(steer * 0.10 * dt)
	velocity = Vector3(flat.x, velocity.y, flat.y)
	slip = lerpf(slip, want_brake * 0.9 * signf(steer if absf(steer) > 0.1 else 1.0), 1.0 - exp(-4.0 * dt))
	if flat.length() > 0.7:
		yaw = atan2(-flat.x, -flat.y) - slip
	body += velocity * dt
	pressure = lerpf(pressure, 0.0, 1.0 - exp(-20.0 * dt))
	strain = 0.0
	chatter = 0.0
	skidding = 0.0
	_force = lerpf(_force, 0.0, 1.0 - exp(-4.0 * dt))
	tilt = _force
	pushing = 0.0


func _come_down() -> void:
	flying = false
	last_air = air_time
	last_leap = Vector2(body.x - _left_at.x, body.z - _left_at.z).length()
	var blow: float = -velocity.dot(normal)
	_rest = 0.0
	if air_time < 0.10:
		return
	landed = blow
	# Skis across throw one over only after a real leap, not after every hop.
	if blow > hard_landing or absf(slip) > 1.0 and velocity.length() > 9.0 and blow > 4.0:
		fell = true
		return
	# Legs that are stretched towards the snow take the blow; hard ones cost speed.
	var hit: float = clampf((blow - hits_from) / (hard_landing - hits_from), 0.0, 1.0)
	velocity *= 1.0 - 0.16 * hit
	tuck *= 1.0 - smoothstep(0.1, 0.5, hit)
	balance = minf(balance, 1.0 - 0.72 * hit)


func _keep_balance(dt: float, fast: float, broken: float) -> void:
	var worse: float = broken * absf(steer) * smoothstep(12.0, 26.0, fast) * 1.05
	worse += smoothstep(1.25, 2.4, strain) * smoothstep(10.0, 24.0, fast) * 0.5
	worse += snow.rough * tuck * smoothstep(24.0, 36.0, fast) * absf(edge) * 0.5
	if snow.kind == SkiSnow.Kind.BARE:
		worse += smoothstep(5.0, 10.0, fast) * 1.5
	# Over a lip the skis carry nothing: they slide, but they do not throw one.
	worse *= smoothstep(0.35, 0.85, pressure)
	balance = clampf(balance + (0.62 - worse) * dt if worse < 0.05 else balance - worse * dt, 0.0, 1.0)
	if balance <= 0.0:
		fell = true


## The legs spring: off the snow, or higher over an edge.
func leap(share: float) -> void:
	if flying or fell:
		return
	_spring = share


func recover() -> void:
	fell = false
	balance = 1.0
	skidding = 0.0
	_overload = 0.0
	landed = -1.0
