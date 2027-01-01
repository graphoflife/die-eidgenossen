class_name CrossRoof
extends RefCounted
## The two boards that keep the rain off a wooden cross. They rest on the end of
## the post and on a small bearer below, so that nothing floats.

const SLOPE: float = 0.6          ## radians
const BITES: float = 0.012        ## metres that the boards sink into the wood
const BEARER_AT: float = 0.62     ## share of the way from the ridge to the eaves

## box = box(center, size, color, basis) of a MeshSketch or SiteSketch; top = middle of the
## upper end of the post; board = length down the slope, thickness, depth.
static func build(box: Callable, top: Transform3D, post_wide: float, board: Vector3, wood: Color, boards: Color) -> void:
	# The lower edge of the ridge, so high that the slopes touch the corners of the post.
	var ridge: float = post_wide * 0.5 * tan(SLOPE) - BITES
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * board.x * 0.5 * cos(SLOPE), ridge - board.x * 0.5 * sin(SLOPE) + board.y * 0.5 * cos(SLOPE), 0.0)
		box.call(top * middle, board, boards, top.basis * Basis(Vector3.BACK, -side * SLOPE))
	var reach: float = board.x * BEARER_AT * cos(SLOPE)
	var thick: float = maxf(board.y * 1.6, 0.045)
	box.call(top * Vector3(0.0, ridge - reach * tan(SLOPE) - thick * 0.5 + BITES, 0.0), Vector3(reach * 2.0, thick, minf(post_wide * 0.8, board.z * 0.6)), wood, top.basis)
