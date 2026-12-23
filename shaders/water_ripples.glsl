#[compute]
#version 450
// One time step of small waves on a square of water that moves along with the
// player. r = height, g = height one step earlier, b = foam. See water_ripples.gd.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D before;
layout(rgba16f, set = 1, binding = 0) uniform restrict writeonly image2D after;

layout(push_constant, std430) uniform Step {
	ivec2 moved;       // cells the square has moved since the last step
	float speed;       // cells per step, squared
	float calming;     // share of the height kept per step
	float foam_kept;
	int count;
	float pad0;
	float pad1;
	vec4 touch[5];     // x, y, radius in cells; w = push up or down in metres
} now;

vec4 at(ivec2 cell) {
	ivec2 size = imageSize(before);
	return any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, size)) ? vec4(0.0) : imageLoad(before, cell);
}

void main() {
	ivec2 cell = ivec2(gl_GlobalInvocationID.xy);
	ivec2 old = cell + now.moved;
	vec4 here = at(old);
	vec4 west = at(old - ivec2(1, 0));
	vec4 east = at(old + ivec2(1, 0));
	vec4 north = at(old - ivec2(0, 1));
	vec4 south = at(old + ivec2(0, 1));
	float around = west.r + east.r + north.r + south.r - 4.0 * here.r;
	float height = (2.0 * here.r - here.g + now.speed * around) * now.calming;
	// A push moves the water without throwing it, so nothing builds up.
	float pushed = 0.0;
	float foam = mix(here.b, (west.b + east.b + north.b + south.b) * 0.25, 0.06) * now.foam_kept;
	for (int i = 0; i < now.count; i++) {
		vec4 touch = now.touch[i];
		float d = length(vec2(cell) - touch.xy) / max(touch.z, 0.5);
		float push = exp(-d * d * 2.0);
		pushed += push * touch.w;
		foam = max(foam, push * clamp(abs(touch.w) * 40.0 - 0.12, 0.0, 0.85));
	}
	imageStore(after, cell, vec4(clamp(height + pushed, -0.3, 0.3), here.r + pushed, foam, 1.0));
}
