shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Compares two neighbouring pictures of one tree for tools/leaf_swap_look.gd. Every point
// knows its bunch of leaves, and where it was one picture earlier, so plain movement
// can be told from a bunch that suddenly lies in front of another.
// Red = sum of: 16 crown, 32 another bunch lies here in front, 64 and it looks clearly
// different, 128 the picture changed more than movement explains.
uniform sampler2D now_ids : filter_nearest;    // x = number of the bunch (1 heart, 2 wood, from 10 on bunches), y = depth
uniform sampler2D old_ids : filter_nearest;
uniform sampler2D now_look : filter_nearest;
uniform sampler2D old_look : filter_nearest;
uniform sampler2D middles : filter_nearest;    // middle of every bunch, world
uniform vec3 now_eye;
uniform vec3 old_eye;
uniform mat3 now_turn;
uniform mat3 old_turn;
uniform vec2 half_view;  // tangent of half the picture, sideways and up
uniform vec2 pixels;
uniform float clear_change = 0.06;  // difference of the strongest colour, 0-1

vec3 ray(vec2 uv, mat3 turn) {
	return turn * vec3((uv.x * 2.0 - 1.0) * half_view.x, (1.0 - uv.y * 2.0) * half_view.y, -1.0);
}

vec2 on_screen(vec3 at, vec3 eye, mat3 turn) {
	vec3 seen = (at - eye) * turn;
	vec2 flat_at = seen.xy / max(-seen.z, 0.001) / half_view;
	return vec2(flat_at.x * 0.5 + 0.5, 0.5 - flat_at.y * 0.5);
}

// Where the leaf of this bunch, seen here now, was in the picture before.
vec2 leaf_before(vec2 uv, float number) {
	vec3 middle = texelFetch(middles, ivec2(int(number + 0.5), 0), 0).xyz;
	vec3 towards = normalize(now_eye - middle);
	vec3 aside = normalize(cross(vec3(0.0, 1.0, 0.0), towards));
	vec3 way = ray(uv, now_turn);
	vec3 off = now_eye + way * dot(middle - now_eye, towards) / dot(way, towards) - middle;
	vec2 on_card = vec2(dot(off, aside), dot(off, cross(towards, aside)));
	towards = normalize(old_eye - middle);
	aside = normalize(cross(vec3(0.0, 1.0, 0.0), towards));
	return on_screen(middle + aside * on_card.x + cross(towards, aside) * on_card.y, old_eye, old_turn);
}

float number_before(vec2 uv) {
	return texture(old_ids, uv).x;
}

// All four points around: no guess at the rim of a leaf.
bool surely(vec2 uv, float number) {
	vec2 step_size = 0.5 / pixels;
	return abs(number_before(uv + step_size) - number) < 0.4 && abs(number_before(uv - step_size) - number) < 0.4
			&& abs(number_before(uv + step_size * vec2(1.0, -1.0)) - number) < 0.4 && abs(number_before(uv + step_size * vec2(-1.0, 1.0)) - number) < 0.4;
}

float strongest(vec3 a, vec3 b) {
	vec3 off = abs(a - b);
	return max(off.x, max(off.y, off.z));
}

void fragment() {
	vec4 here = texture(now_ids, UV);
	vec3 look = texture(now_look, UV).rgb;
	float sum = here.x > 0.5 ? 16.0 : 0.0;
	if (here.x > 9.5) {
		float other = number_before(leaf_before(UV, here.x));
		if (other > 9.5 && abs(other - here.x) > 0.5) {
			vec2 there = leaf_before(UV, other);
			if (surely(there, other) && surely(leaf_before(UV, here.x), other)) {
				sum += 32.0;
				sum += strongest(look, texture(old_look, there).rgb) > clear_change ? 64.0 : 0.0;
			}
		}
	}
	if (here.x > 0.5) {
		vec2 before = here.x > 9.5 ? leaf_before(UV, here.x) : on_screen(now_eye + ray(UV, now_turn) * here.y, old_eye, old_turn);
		float least = 1.0;
		for (int y = -2; y <= 2; y++) {
			for (int x = -2; x <= 2; x++) {
				least = min(least, strongest(look, texture(old_look, before + vec2(float(x), float(y)) / pixels).rgb));
			}
		}
		sum += least > clear_change ? 128.0 : 0.0;
	}
	COLOR = vec4(sum / 255.0, 0.0, 0.0, 1.0);
}
