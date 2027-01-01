// Everything of the natural rock, for boulder.gdshader.
#include "patterns.gdshaderinc"
#include "rock_surface.gdshaderinc"
#include "ground_color.gdshaderinc"
#include "snow.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform float land_size = 1024.0;
uniform float land_pixels = 1025.0;
// 1 = nagelfluh of the Rossberg and Rigi: rounded pebbles baked into brown sandstone.
uniform float conglomerate = 0.0;
// 1 = the beds lie as each block fell, 0 = level, as in the living rock.
uniform float tumbled = 0.0;
// In a new place rocks come up near ones first; no rock beyond this many metres. See new_growth.gd.
uniform float grown_to = 100000.0;
global uniform float wetness;

varying vec3 lit_pos;
varying vec3 face;
varying vec4 own;
varying float above;  // metres above the ground
varying vec3 inside;  // place in the block itself, metres
varying flat float half_high;  // about half its height
varying flat vec3 axis_x;
varying flat vec3 axis_y;
varying flat vec3 axis_z;
#include "surface_light.gdshaderinc"

void vertex() {
	if (grown_to < 99999.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		VERTEX = mix(root, VERTEX, 1.0 - smoothstep(grown_to * 0.72, grown_to, distance(root.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz)));
	}
	lit_pos = VERTEX;
	face = NORMAL;
	own = INSTANCE_CUSTOM;
	half_high = length(MODEL_MATRIX[1].xyz);
	axis_x = normalize(MODEL_MATRIX[0].xyz);
	axis_y = normalize(MODEL_MATRIX[1].xyz);
	axis_z = normalize(MODEL_MATRIX[2].xyz);
	inside = (VERTEX - MODEL_MATRIX[3].xyz) * mat3(axis_x, axis_y, axis_z);
	vec2 uv = ((VERTEX.xz / land_size + 0.5) * (land_pixels - 1.0) + 0.5) / land_pixels;
	above = VERTEX.y - textureLod(height_tex, uv, 0.0).r;
}

float hashed(vec3 at) {
	return fract(sin(dot(at, vec3(12.99, 78.23, 37.72))) * 43758.55);
}

// Pebbles as cells in space: x = 1 in the middle of one, y = its random number.
vec2 pebbles(vec3 p) {
	vec3 low = floor(p - 0.5);
	vec2 best = vec2(9.0, 0.0);
	for (int i = 0; i < 8; i++) {
		vec3 cell = low + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		float own_number = hashed(cell);
		vec3 middle = cell + 0.5 + (vec3(own_number, fract(own_number * 17.3), fract(own_number * 71.9)) - 0.5) * 0.5;
		vec3 off = (p - middle) * vec3(1.0, 1.35, 1.0);
		float apart = length(off) / (0.40 + 0.34 * fract(own_number * 7.7));
		if (apart < best.x) {
			best = vec2(apart, own_number);
		}
	}
	return vec2(1.0 - smoothstep(0.80, 1.0, best.x), best.y);
}

vec3 nagelfluh(vec3 p, float light, float broad, float fine, float away) {
	vec3 matrix = mix(vec3(0.125, 0.092, 0.066), vec3(0.290, 0.225, 0.165), light);
	// Beds of coarse and fine gravel.
	float bed = smoothstep(0.35, 0.65, fract(p.y * 0.21 + p.x * 0.05 + broad * 0.5));
	vec3 far_color = mix(matrix, vec3(0.330, 0.292, 0.248), 0.45 + 0.2 * bed) * (0.78 + 0.44 * fine);
	float seen = 1.0 - smoothstep(9.0, 26.0, away);
	if (seen <= 0.0) {
		return far_color;
	}
	vec2 stone = pebbles(p * mix(8.0, 13.0, bed) + (vec3(fine, broad, light) - 0.5) * 0.9);
	float kind = fract(stone.y * 5.3);
	vec3 pebble = kind < 0.4 ? vec3(0.300, 0.300, 0.290) : (kind < 0.62 ? vec3(0.360, 0.170, 0.110) : (kind < 0.85 ? vec3(0.400, 0.330, 0.220) : vec3(0.520, 0.490, 0.440)));
	return mix(far_color, mix(matrix * 0.72, mix(far_color, pebble, 0.42) * (0.75 + 0.5 * fract(stone.y * 31.0)), stone.x), seen);
}

void fragment() {
	vec3 n = normalize(face);
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(12.0, 40.0, away);
	vec3 bend;
	vec3 color;
	if (tumbled > 0.5) {
		mat3 axes = mat3(axis_x, axis_y, axis_z);
		color = rock_surface(inside + own.z * 40.0, n * axes, 2.6, away, bend) * mix(0.8, own.x, 0.6);
		bend = axes * bend;
	} else {
		color = rock_surface(lit_pos + own.z * 40.0, n, 2.6, away, bend) * mix(0.8, own.x, 0.6);
	}
	// Noise from two sides, so that nothing is smeared on steep faces.
	vec2 flat_uv = lit_pos.xz + lit_pos.y * vec2(0.71, -0.53);
	float broad = texture(noise_tex, flat_uv * 0.19 + own.z).r;
	float fine = texture(noise_tex, flat_uv * 1.3 + own.z * 3.0).r;
	float grain = near > 0.0 ? texture(noise_tex, flat_uv * 5.1).r : 0.5;
	// Limestone: greyer than the warm rock of the cliffs.
	color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))) * vec3(1.0, 0.985, 0.94), 0.6) * (0.74 + 0.36 * broad);

	if (conglomerate > 0.0) {
		color = nagelfluh(lit_pos, clamp(dot(color, vec3(1.3)), 0.0, 1.0), broad, fine, away) * mix(0.8, own.x, 0.6);
	}

	// Lichen: pale crusts, and orange ones in the sun.
	float crust = smoothstep(0.60, 0.66, fine * 0.65 + broad * 0.35 + 0.16 * (own.w - 0.6) + 0.05 * (grain - 0.5));
	float orange = smoothstep(0.62, 0.68, texture(noise_tex, flat_uv.yx * 0.83 + own.z * 5.0).r + 0.12 * (own.w - 0.8));
	color = mix(color, vec3(0.36, 0.38, 0.29) * (0.75 + 0.5 * grain), crust * own.w * 0.75);
	color = mix(color, vec3(0.42, 0.205, 0.045) * (0.7 + 0.6 * grain), orange * own.w * own.w * smoothstep(-0.2, 0.5, n.y) * 0.7);

	// Moss: thickest on top and to the north (-z), with ragged soft edges.
	float grows = n.y * 0.72 - n.z * 0.20 + (broad - 0.5) * 1.3 + (fine - 0.5) * 0.9 + own.y * 0.95 - 0.98;
	float moss = smoothstep(0.0, 0.16, grows + (grain - 0.5) * 0.14) * smoothstep(0.02, 0.18, own.y);
	float cushion = smoothstep(0.0, 0.5, grows);
	vec3 green = mix(vec3(0.034, 0.066, 0.012), vec3(0.098, 0.142, 0.026), clamp((fine - 0.5) * 1.5 + (grain - 0.5) * 1.1 + cushion * 0.5 + 0.12, 0.0, 1.0));
	color = mix(color, green, moss * 0.94);


	// Earth and grass at the foot.
	float foot = 1.0 - smoothstep(0.0, min(0.10 + 0.16 * broad, half_high * 0.3), above - min(0.02, half_high * 0.1) - min(0.10, half_high * 0.2) * (fine - 0.4));
	vec3 soil = mix(vec3(0.070, 0.048, 0.028) * (1.0 + conglomerate * 0.9), meadow_color(lit_pos.xz, lit_pos.y, noise_tex) * 0.8, smoothstep(0.35, 0.6, fine) * (1.0 - conglomerate));
	soil = mix(soil, vec3(0.60, 0.63, 0.67), old_snow(lit_pos.xz, lit_pos.y, noise_tex));
	color = mix(color, soil, foot * 0.8);

	float soaked = max(wetness, 0.0) * (1.0 - moss * 0.5);
	color *= mix(1.0, 0.52, soaked);
	float white = smoothstep(broad * 0.8, broad * 0.8 + 0.2, fresh_snow(lit_pos.y) * smoothstep(0.2, 0.7, n.y) * 1.1);
	ALBEDO = mix(color, SNOW_COLOR, white);
	ROUGHNESS = mix(0.93, 0.36, soaked * (1.0 - white));
	SPECULAR = 0.3;
	AO = mix(1.0, 0.55, foot);
	AO_LIGHT_AFFECT = 0.3;
	BACKLIGHT = green * moss * 0.25;
	vec3 soft = vec3(fine - 0.5, 0.0, broad - 0.5) * 0.9 + vec3(grain - 0.5, 0.0, 0.5 - grain) * 0.5 * near;
	bend = mix(bend, soft, moss) * (1.0 - white * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bend), 0.0)).xyz);
}
