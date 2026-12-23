shader_type spatial;
// The player's cloak. cloak.gd moves a net of 9 x 7 points; here a smooth
// surface with folds runs through them and stays outside the body. UV = place on the cloth, y down.
render_mode cull_disabled;
uniform vec3 net[63];
// The body as rods, see body_capsules.gd (same order and rules there).
const int RODS = 21;
uniform vec3 rod_from[21];
uniform vec3 rod_to[21];
uniform vec2 thick[21];
uniform vec3 hips;
uniform vec3 chest;
uniform vec3 along = vec3(0.0, 1.0, 0.0);
uniform float tilted = 0.0;
// More room between body and cloth while somebody lies or rolls, metres.
uniform float loose = 0.0;
uniform float floor_height = -100.0;
uniform vec3 outer_color;
uniform vec3 lining_color;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float snowed = 0.0;
global uniform float wetness;
varying vec3 lit_pos;
varying vec3 up_normal;
varying float fold;
#include "include/surface_light.gdshaderinc"
#include "include/room.gdshaderinc"
#include "include/figure_surface.gdshaderinc"

const int COLUMNS = 9;
const int ROWS = 7;
const float WOOL = 0.017;

vec4 curve(float t) {
	float t2 = t * t;
	float t3 = t2 * t;
	return 0.5 * vec4(-t3 + 2.0 * t2 - t, 3.0 * t3 - 5.0 * t2 + 2.0, -3.0 * t3 + 4.0 * t2 + t, t3 - t2);
}

vec3 cloth_at(vec2 uv) {
	vec2 at = uv * vec2(float(COLUMNS - 1), float(ROWS - 1));
	ivec2 cell = clamp(ivec2(floor(at)), ivec2(0), ivec2(COLUMNS - 2, ROWS - 2));
	vec4 across = curve(at.x - float(cell.x));
	vec4 down = curve(at.y - float(cell.y));
	vec3 sum = vec3(0.0);
	for (int j = 0; j < 4; j++) {
		int row = clamp(cell.y + j - 1, 0, ROWS - 1) * COLUMNS;
		vec3 line = net[row + clamp(cell.x - 1, 0, COLUMNS - 1)] * across.x + net[row + cell.x] * across.y
				+ net[row + cell.x + 1] * across.z + net[row + clamp(cell.x + 2, 0, COLUMNS - 1)] * across.w;
		sum += line * down[j];
	}
	return sum;
}

float folds(vec2 uv) {
	float deep = smoothstep(0.16, 1.0, uv.y);
	return (sin(uv.x * 34.0 + sin(uv.y * 3.0) * 0.8) * 0.65 + sin(uv.x * 19.0 + 1.7) * 0.35) * deep;
}

bool touches(int i, vec2 uv) {
	bool low = uv.y > 0.26;
	if (i < 4) {
		return true;
	} else if (i < 6) {
		return low;
	} else if (i == 7) {
		return uv.y > 0.18 && uv.x >= 0.32;
	} else if (i < 9 || i == 16 || i == 17) {
		return uv.x >= 0.32;
	} else if (i < 12 || i == 20) {
		return uv.x <= 0.49;
	} else if (i == 12 || i == 14) {
		return low && uv.x >= 0.26;
	}
	return low && uv.x <= 0.66;
}

// Moves a point out of the body, away from the line through its middle.
vec3 push_out(vec3 p, vec2 uv) {
	float t = clamp(dot(p - hips, along) / max(dot(chest - hips, along), 0.05), -0.8, 1.3);
	vec3 out_way = p - mix(hips, chest, t);
	out_way += along * (max(dot(p - chest, along) - 0.05, 0.0) - dot(out_way, along));
	out_way /= max(length(out_way), 0.0001);
	for (int i = 0; i < RODS; i++) {
		if (thick[i].x == 0.0 || !touches(i, uv)) {
			continue;
		}
		vec3 axis = rod_to[i] - rod_from[i];
		if (tilted < 0.5 && (i == 20 || i == 16 && axis.y * axis.y < 0.3 * dot(axis, axis))) {  // blanket roll, flat scabbard: cloth lies on top
			vec2 beside = p.xz - rod_from[i].xz;
			float share = clamp(dot(beside, axis.xz) / dot(axis.xz, axis.xz), 0.0, 1.0);
			float most = mix(thick[i].x, thick[i].y, share) + WOOL + loose + 0.006;
			vec2 off = beside - axis.xz * share;
			float left = most * most - dot(off, off);
			if (left > 0.0) {
				p.y = max(p.y, rod_from[i].y + axis.y * share + sqrt(left));
			}
			continue;
		}
		float s = clamp(dot(p - rod_from[i], axis) / dot(axis, axis), 0.0, 1.0);
		vec3 d = p - rod_from[i] - axis * s;
		float r = mix(thick[i].x, thick[i].y, s) + WOOL + loose + (i == 7 || i == 8 || i == 10 || i == 11 || i == 16 ? 0.006 : 0.0);  // thin rods
		float c = dot(d, d) - r * r;
		float b = dot(d, out_way);
		// Never between the body and the scabbard, the left arm or the bag of somebody who lies.
		float behind = i == 16 ? 0.16 : (i == 6 || i == 7 || i >= 18 && tilted > 0.0 ? 0.12 : 0.0);
		if (c < 0.0 || b < 0.0 && b > -behind && b * b > c) {
			p += out_way * (-b + sqrt(b * b - c));
		}
	}
	p.y = max(p.y, floor_height + 0.015);
	return p;
}

vec3 drawn_at(vec2 uv) {
	const float GAP = 0.012;
	vec3 right = cloth_at(uv + vec2(GAP, 0.0)) - cloth_at(uv - vec2(GAP, 0.0));
	vec3 low = cloth_at(uv + vec2(0.0, GAP)) - cloth_at(uv - vec2(0.0, GAP));
	vec3 p = cloth_at(uv) + normalize(cross(right, low)) * folds(uv) * 0.019;
	for (int turn = 0; turn < 6; turn++) {
		p = push_out(p, uv);
	}
	return p;
}

// Near enough for the slope, which only shades the wool.
vec3 slope_at(vec2 uv) {
	return push_out(cloth_at(uv) + normalize(cross(cloth_at(uv + vec2(0.012, 0.0)) - cloth_at(uv), cloth_at(uv + vec2(0.0, 0.012)) - cloth_at(uv))) * folds(uv) * 0.019, uv);
}

void vertex() {
	const float GAP = 0.014;
	fold = folds(UV);
	VERTEX = drawn_at(UV);
	if (!IN_SHADOW_PASS) {
		// The slope is measured on the finished cloth, so it shows arm and folds.
		NORMAL = normalize(cross(slope_at(UV + vec2(GAP, 0.0)) - slope_at(UV - vec2(GAP, 0.0)), slope_at(UV + vec2(0.0, GAP)) - slope_at(UV - vec2(0.0, GAP))));
	}
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_normal = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec2 metres = UV * vec2(1.35, 0.80);
	float near = 1.0 - smoothstep(2.0, 6.0, length(VERTEX));
	float edge = min(min(UV.x, 1.0 - UV.x) * 1.35, (1.0 - UV.y) * 0.80);
	vec3 color = outer_color;
	if (FRONT_FACING) {
		// Woven border, frayed hem, dust from the road.
		float border = smoothstep(0.036, 0.040, edge) - smoothstep(0.066, 0.070, edge);
		float beads = 0.55 + 0.45 * step(0.0, sin(metres.x * 210.0) * sin(metres.y * 210.0));
		color = mix(color, lining_color * beads, border * 0.85);
		float dusty = smoothstep(0.62, 1.05, UV.y + (texture(noise_tex, metres * 1.3).r - 0.5) * 0.7);
		color = mix(color, vec3(0.30, 0.17, 0.09), dusty * 0.42);
		// Two mended places with coarse stitches.
		for (int i = 0; i < 2; i++) {
			vec4 patch = i == 0 ? vec4(0.310, 0.760, 0.050, 0.095) : vec4(0.60, 0.60, 0.034, 0.062);
			vec2 q = (UV - patch.xy) * mat2(vec2(0.98, 0.14), vec2(-0.10, 0.99)) / patch.zw;
			float far = max(abs(q.x), abs(q.y));
			if (far < 1.0) {
				color = i == 0 ? vec3(0.17, 0.075, 0.042) : outer_color * vec3(0.80, 1.3, 1.2);
				float stitch = step(0.80, far) * step(far, 0.90) * step(0.0, sin((abs(q.x) > abs(q.y) ? q.y : q.x) * 26.0));
				color = mix(color, vec3(0.55, 0.43, 0.25), stitch * 0.35);
				color *= 0.75 + 0.25 * smoothstep(1.0, 0.94, far);
			}
		}
	} else {
		color = lining_color * 0.8;
	}
	color *= 0.80 + 0.26 * fold * (FRONT_FACING ? 1.0 : -1.0);
	color = cloth(color, metres, near, noise_tex, 0.0);
	n = bumped(n, VERTEX, metres, noise_slope(noise_tex, metres, vec2(2.4, 1.0), 0.013));
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	color *= 1.0 + 0.45 * rim;
	float soaked = wetness * (in_room(lit_pos) ? 0.4 : 1.0);
	color *= mix(1.0, 0.68, soaked);
	float lying = snowed * smoothstep(0.35, 0.75, up_normal.y + (texture(noise_tex, metres * 3.0).r - 0.5) * 0.8);
	lying *= in_room(lit_pos) || !FRONT_FACING ? 0.0 : 1.0;
	ALBEDO = mix(color, vec3(0.70, 0.735, 0.79), lying);
	ROUGHNESS = mix(0.95, 0.62, soaked);
	SPECULAR = 0.07;
	// Low sun glows through the wool.
	BACKLIGHT = outer_color * 0.22;
	NORMAL = n;
}
