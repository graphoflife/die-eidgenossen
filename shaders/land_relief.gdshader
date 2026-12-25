shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Painted once at the start by far_land.gd: what the shape of the real land
// tells about its surface. rg = slope east and south, b = gully (0) to rib (1),
// a = hollow (0) to exposed ridge (1).
uniform sampler2D heights : repeat_disable, filter_linear;
uniform vec4 square;           // painted here: x and z of the corner, width, depth
uniform vec4 frame;            // the same for the picture of the heights
uniform float spacing;         // metres between two heights
// Where the first picture ends the second one, every 100 metres, goes on.
uniform sampler2D wide_heights : repeat_disable, filter_linear;
uniform vec4 wide_frame;
uniform bool has_wide = false;
uniform vec2 pattern_zero;
uniform float widest = 260.0;  // metres between the largest gullies
uniform int gully_sizes = 6;

const float SLOPE_RANGE = 3.0;

const float METRES = 65535.0 * 0.25;

float height_at(vec2 xz) {
	float height = textureLod(heights, (xz - frame.xy) / frame.zw, 0.0).r;
	if (has_wide) {
		vec2 inside = min(xz - frame.xy, frame.xy + frame.zw - xz);
		float fine = smoothstep(100.0, 1500.0, min(inside.x, inside.y));  // as in far_land.gdshader
		height = mix(textureLod(wide_heights, (xz - wide_frame.xy) / wide_frame.zw, 0.0).r, height, fine);
	}
	return height * METRES;
}

vec2 slope_at(vec2 xz, float wide) {
	return vec2(height_at(xz + vec2(wide, 0.0)) - height_at(xz - vec2(wide, 0.0)),
			height_at(xz + vec2(0.0, wide)) - height_at(xz - vec2(0.0, wide))) / (2.0 * wide);
}

vec2 scatter(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

// Ribs and gullies that run down the slope. x = height -1 to 1, yz = its slope.
vec3 ribs(vec2 p, vec2 across) {
	vec2 cell = floor(p);
	vec3 sum = vec3(0.0);
	float weights = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 at = cell + vec2(float(i), float(j));
			vec2 random = scatter(at);
			vec2 off = p - at - 0.15 - 0.7 * random;
			float weight = exp(-dot(off, off) * 2.6);
			float phase = dot(off, across) * TAU * 0.85 + random.x * 1.6;
			sum += vec3(cos(phase), -sin(phase) * across * TAU * 0.85) * weight;
			weights += weight;
		}
	}
	return sum / max(weights, 0.0001);
}

void fragment() {
	vec2 xz = square.xy + UV * square.zw;
	float apart = spacing;
	if (has_wide) {
		vec2 inside = min(xz - frame.xy, frame.xy + frame.zw - xz);
		apart = mix(100.0, spacing, smoothstep(100.0, 1500.0, min(inside.x, inside.y)));
	}
	vec2 slope = slope_at(xz, apart);
	vec2 broad = slope_at(xz, apart * mix(2.0, 4.0, step(apart, 60.0)));
	// Water carves slopes; sheer walls keep their own shape.
	float steep = smoothstep(0.12, 0.85, length(slope)) * mix(1.0, 0.75, smoothstep(1.1, 2.4, length(slope)));

	// Each finer set of gullies follows the slopes of the coarser ones and so
	// branches off them, as running water does.
	vec2 fall = mix(broad, slope, 0.35);
	vec2 cut = vec2(0.0);
	float relief = 0.0;
	float strength = 0.5;
	float size = widest;
	for (int i = 0; i < gully_sizes; i++) {
		vec2 down = fall + cut * 0.9;
		vec2 across = vec2(-down.y, down.x) / max(length(down), 0.0001);
		vec3 rib = ribs((xz + pattern_zero) / size + float(i) * 7.3, across);
		cut += rib.yz * strength * 0.17 * steep;
		relief += rib.x * strength;
		strength *= 0.70;
		size *= 0.47;
	}
	slope += cut;

	// Is the spot lower or higher than the land around it?
	float here = height_at(xz);
	float close = 0.0;
	float far = 0.0;
	for (int i = 0; i < 8; i++) {
		float turn = (float(i) + 0.5) * TAU / 8.0;
		vec2 side = vec2(cos(turn), sin(turn));
		close += height_at(xz + side * 60.0) / 8.0;
		far += height_at(xz + side * 260.0) / 8.0;
	}
	float exposed = 0.5 + (here - close) / 60.0 + (here - far) / 300.0;

	COLOR = vec4(clamp(slope / SLOPE_RANGE * 0.5 + 0.5, 0.0, 1.0), clamp(0.5 + relief * 0.36 * steep, 0.0, 1.0), clamp(exposed, 0.0, 1.0));
}
