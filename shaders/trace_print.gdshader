shader_type spatial;
render_mode depth_draw_never, diffuse_burley, specular_schlick_ggx;
// Prints of feet in soft ground and snow, trodden earth, white splashes.
// Instance custom: x = depth of the print, y = kind, z = random, w = seen up to, metres.
#include "include/snow.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;

varying flat float kind;
varying flat float luck;
varying float strength;
varying float white;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	kind = floor(INSTANCE_CUSTOM.y + 0.5);
	luck = INSTANCE_CUSTOM.z;
	white = smoothstep(0.12, 0.45, fresh_snow(root.y));
	float away = distance(root, eye);
	strength = 1.0 - smoothstep(INSTANCE_CUSTOM.w * 0.6, INSTANCE_CUSTOM.w, away);
	// Feet sink into snow; earth and splashes are covered by it.
	strength *= mix(INSTANCE_CUSTOM.x, kind < 5.5 ? 0.85 : 0.0, white);
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// A little towards the viewer, more from afar: never at odds with the ground.
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen *= 1.0 - (0.012 + 0.0016 * away) / max(length(seen), 0.1);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

float pad(vec2 q, vec2 at, vec2 size) {
	return 1.0 - smoothstep(0.70, 1.0, length((q - at) / size));
}

float toe(vec2 q, vec2 from, vec2 to, float wide) {
	vec2 way = to - from;
	float share = clamp(dot(q - from, way) / dot(way, way), 0.0, 1.0);
	return 1.0 - smoothstep(0.6, 1.0, length(q - from - way * share) / (wide * mix(1.0, 0.55, share)));
}

// q.y = -1: ahead.
float press(vec2 q, float kind_of, float dice) {
	if (kind_of < 0.5 || (kind_of > 2.5 && kind_of < 3.5)) {
		// Cloven: two halves, narrow and pointed for deer, broad for cattle.
		bool cattle = kind_of > 2.5;
		vec2 half_print = vec2(abs(q.x) - (cattle ? 0.43 : 0.33), q.y);
		float point = mix(cattle ? 0.72 : 0.42, 1.0, smoothstep(-0.95, 0.35, q.y));
		half_print.x -= (1.0 - point) * -0.22;
		return pad(half_print, vec2(0.0, 0.02), vec2((cattle ? 0.40 : 0.29) * point, 0.92));
	}
	if (kind_of < 1.5) {
		// Fox: two toes ahead, two beside, a small pad, claws.
		float side = abs(q.x);
		float all = max(pad(vec2(side, q.y), vec2(0.23, -0.52), vec2(0.20, 0.30)), pad(vec2(side, q.y), vec2(0.60, -0.10), vec2(0.20, 0.30)));
		all = max(all, pad(q, vec2(0.0, 0.42), vec2(0.42, 0.32)));
		return max(all, 0.7 * pad(vec2(side, q.y), vec2(0.20, -0.90), vec2(0.055, 0.09)));
	}
	if (kind_of < 2.5 || kind_of > 3.5 && kind_of < 4.5) {
		// Bird: three toes ahead, one behind; ducks have webs between them.
		float all = max(toe(q, vec2(0.0, 0.25), vec2(0.0, -0.92), 0.12), toe(vec2(abs(q.x), q.y), vec2(0.0, 0.25), vec2(0.70, -0.62), 0.12));
		if (kind_of > 3.0) {
			float web = step(q.y, 0.25) * smoothstep(-0.80, -0.62, q.y + abs(sin(q.x * 4.4)) * 0.12) * (1.0 - smoothstep(0.0, 0.06, abs(q.x) - (0.25 - q.y) * 0.80));
			return max(all, web * 0.55);
		}
		return max(all, toe(q, vec2(0.0, 0.25), vec2(0.04, 0.88), 0.11));
	}
	if (kind_of < 5.5) {
		// Hare, badger: a plain long sole.
		return pad(q, vec2(0.0), vec2(0.62, 0.95));
	}
	float cloud = texture(noise_tex, q * 0.16 + dice * 3.0).r;
	float edge = length(q) + (cloud - 0.5) * 0.9;
	if (kind_of < 6.5) {
		return 1.0 - smoothstep(0.35, 0.95, edge);
	}
	// Splashes below a nest: a few big ones and many small.
	float spots = smoothstep(0.60, 0.66, texture(noise_tex, q * 0.42 + dice).r + 0.16 * (1.0 - length(q)));
	return spots * (1.0 - smoothstep(0.55, 0.95, length(q)));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float deep = press(q, kind, luck);
	if (kind < 5.5) {
		// The far wall of the print catches light, the near one lies in shade.
		vec2 e = vec2(0.05, 0.0);
		vec2 slope = vec2(press(q + e.xy, kind, luck) - press(q - e.xy, kind, luck), press(q + e.yx, kind, luck) - press(q - e.yx, kind, luck));
		NORMAL = normalize(NORMAL + (TANGENT * slope.x + BINORMAL * -slope.y) * 0.45);
	}
	vec3 earth = kind > 5.5 && kind < 6.5 ? vec3(0.105, 0.070, 0.040) * (0.7 + 0.6 * texture(noise_tex, q * 0.6 + luck).r) : vec3(0.045, 0.030, 0.017);
	vec3 color = mix(earth * mix(1.0, 0.7, wetness), vec3(0.24, 0.285, 0.37), white);
	if (kind > 6.5) {
		color = vec3(0.50, 0.49, 0.44);
	}
	ALBEDO = color;
	ROUGHNESS = mix(0.95, 0.35, wetness * (1.0 - white));
	SPECULAR = 0.15;
	ALPHA = deep * strength;
}
