class_name FigureGait
extends RefCounted
## How much a body does in every step: our own numbers, and how much of the borrowed
## movement of GaitTable replaces them.
## Pairs: x = walking, y = running. Angles in radians, lengths in metres.

## Turn of the hips with the leading leg; how far they sink on the side of the free leg.
var hip_turn := Vector2(0.125, 0.150)
var hip_sink := Vector2(0.075, 0.060)
## The body goes over the foot that carries.
var sway := Vector2(0.024, 0.010)
## The chest turns against the hips.
var chest_turn := Vector2(0.105, 0.240)
## Share of the sinking hips that the chest takes back.
var chest_level: float = 0.55
## Fall between two steps: walking a dip while both feet carry, running a spring.
var dip: float = 0.023
var spring: float = 0.040
var spring_low: float = 0.045
var lean := Vector2(0.060, 0.330)
## Arms: swing from the shoulder, how far behind its middle lies, bend of the elbow.
var arm_swing := Vector2(0.34, 0.62)
var arm_back := Vector2(0.04, 0.30)
var arm_bend: float = 0.30
var bend_more := Vector2(0.14, 1.42)
## The elbow bends more when the arm comes forward; the hand follows last.
var bend_swing := Vector2(0.20, 0.20)
var hand_late := Vector2(0.16, 0.16)
## How much later than the upper arm, as a turn of the stride.
var fore_delay: float = 0.40
var hand_delay: float = 0.40
## Running: how far the elbows stay from the body and how far the hands come in before it.
var run_elbow: float = 0.05
var run_inward: float = 0.40
## Walking: the same for the elbows; how much lower the hips are, so that no knee is ever stiff.
var walk_elbow: float = 0.045
var soft: float = 0.0
## Standing: bend of the elbow, how far the hand hangs down from there, how much it closes.
var rest_bend: float = 0.30
var hand_hang: float = 0.0
var loose_hand: float = 0.42
## Share of the usual time a running foot stays on the ground: less = a longer flight.
var run_stance: float = 0.86
## Steps in a long skirt.
var skirt_step := Vector2(1.0, 0.74)
## Shares of the library's movement (GaitTable) in place of the numbers above. The walk is
## mostly the library's: arms, hips, much of the legs, under a quieter chest. Its run jumps
## too high and turns too far for a real person: of that only a little.
var take_legs := Vector2(0.4, 0.1)
var take_hips := Vector2(0.6, 0.0)
## Up and down.
var take_high := Vector2(0.7, 0.0)
var take_chest := Vector2(0.6, 0.0)
var take_arms := Vector2(0.7, 0.35)


## How far walking hips sink, sway and dip (x, y, z). whole: 1 = this set, 0 = the usual
## one, for small steps aside, backwards and on stairs, where bold hips would jerk the knees.
func hips_walking(whole: float) -> Vector3:
	return Vector3(0.075, 0.024, 0.023).lerp(Vector3(hip_sink.x, sway.x, dip), whole)
