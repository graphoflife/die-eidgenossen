// Hair: strips with a picture of strands. COLOR: red = tone
// of the lock, green = way to the tips, blue = light that comes down to it.
// UV2.y = layer of the picture. See tools/grow_hair.py.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Red = light and dark strands, alpha = where there is hair.
uniform sampler2DArray strands : repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec3 hair_color : instance_index(0) = vec3(0.08, 0.042, 0.022);
instance uniform vec3 skin_color : instance_index(1) = vec3(0.56, 0.32, 0.20);
// How much of the colour of the skin combed-back hair takes on at its very edge.
const float INTO_SKIN = 0.55;
// The sun lights hair twice as strongly as painted skin (PAINTED_SUN): so half the colour of the skin, and a little less as a
// soft shadow at the root. More would shine as a pale rim.
const vec3 SKIN_AT_HAIR = vec3(0.34, 0.27, 0.22);
// How strong broad and fine strands are painted on combed hair.
const vec2 STRANDS = vec2(0.55, 0.50);
// How far hanging hair is out of its place, metres, right, up, back: see scripts/player/hair_swing.gd.
instance uniform vec3 hair_swing : instance_index(7) = vec3(0.0);
const float SIMPLE_TONE = 0.72;
global uniform float wetness;
varying vec3 lit_pos;
varying flat float stuff;
varying flat float layer;
varying vec3 strand_way;
// Of simple hair: 1 = looks away from the head, 0 = towards it, where the sun hardly comes.
varying float outwards;
#define TURNED_TO_THE_HEAD
#include "person_light.gdshaderinc"
#include "room.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stuff = UV2.x + 0.5;
	layer = UV2.y;
	outwards = layer > 4.5 ? COLOR.r : 1.0;
	// Of simple hair COLOR.a says how firmly it is held; the ends move most.
	float loose = layer > 4.5 ? 1.0 - COLOR.a : 0.0;
	VERTEX += hair_swing * loose * loose;
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.012;
	}
}

void fragment() {
	vec3 n = dot(NORMAL, NORMAL) > 0.5 ? NORMAL : VIEW;
	bool simple = layer > 4.5;  // large soft clumps without strands, see tools/people/simple_hair.py
	bool combed = layer > 3.5 && !simple;  // one combed surface, UV in metres
	bool solid = layer > 2.5;  // locks of painted heads: closed forms
	n = FRONT_FACING || layer < 0.5 ? n : -n;  // single locks always show their outer side
	if (combed) {
		// Where the sheet turns away the light stays calm: no glitter along its rim.
		n = normalize(n + VIEW * max(0.12 - dot(n, VIEW), 0.0));
	}
	float soaked = wetness * (in_room(lit_pos) ? 0.4 : 1.0);
	vec4 lock = solid ? vec4(1.0) : texture(strands, vec3(UV, layer));
	// Smaller pictures of far hair would lose the thin ends.
	vec2 texel = fwidth(UV) * 2048.0;
	ALPHA = clamp(lock.a * (1.0 + 0.25 * log2(max(max(texel.x, texel.y), 1.0))), 0.0, 1.0);
#ifndef SOFT_EDGES
	ALPHA_SCISSOR_THRESHOLD = 0.42;
#endif
	vec3 across = cross(dFdy(VERTEX), n);
	vec3 down = cross(n, dFdx(VERTEX));
	vec3 along = across * dFdx(UV.y) + down * dFdy(UV.y);
	float size = dot(along, along);
	strand_way = size > 1e-22 && size < 1e12 ? along * inversesqrt(size) : vec3(0.0, 1.0, 0.0);
	// The rim of a strand is dark in the picture; that would draw outlines.
	float tone = mix(0.45, lock.r, smoothstep(0.45, 0.95, lock.a));
	if (solid) {
		// A few broad strokes along the lock, darker at its rim.
		float stroke = texture(noise_tex, vec2(UV.x * 0.9 + COLOR.r * 7.0, UV.y * 0.16)).r;
		tone = 0.62 + 0.55 * (stroke - 0.5);
	}
	if (combed) {
		// Fine painted strands: broad ones, thin ones in them, calm from far away.
		float broad = texture(noise_tex, vec2(UV.x * 9.0, UV.y * 0.9)).r - 0.5;
		float fine = texture(noise_tex, vec2(UV.x * 46.0 + 0.3, UV.y * 1.6)).r - 0.5;
		tone = 0.64 + STRANDS.x * broad + STRANDS.y * fine;
		// The tips end in thin strands instead of one cut.
		float left = (1.0 - COLOR.g) * 9.0;
		ALPHA = clamp((left - 0.55 - 2.4 * max(fine, -0.12) - 1.0 * broad) * 1.6, 0.0, 1.0);
		// COLOR.r = 0: it also begins in thin strands, at a hairline.
		float root = (1.0 - UV.y - 0.004 - 0.030 * max(fine, -0.12) - 0.012 * broad) * 260.0;
		ALPHA *= mix(clamp(root, 0.0, 1.0), 1.0, clamp(COLOR.r * 2.0, 0.0, 1.0));
	}
	if (simple) {
		tone = SIMPLE_TONE;
		// One calm band of shine: the way of the hair is down the head, the same for neighbouring triangles.
		vec3 down_head = (VIEW_MATRIX * (MODEL_MATRIX * vec4(0.0, 1.0, 0.45, 0.0))).xyz;
		strand_way = normalize(down_head - n * dot(n, down_head));
	}
	float parting = 0.0;
	float near_skin = 0.0;
	if (combed) {
		// UV.y = 1 at the root. COLOR.r over a half: here the hair begins at a parting, a soft line of skin.
		float ragged = texture(noise_tex, vec2(UV.x * 30.0, 0.5)).r - 0.5;
		parting = max(COLOR.r - 0.5, 0.0) * 2.0 * smoothstep(0.0055, 0.0010, 1.0 - UV.y + 0.003 * ragged);
	}
	vec3 color = (hair_color + 0.007) * (0.10 + 1.02 * tone) * mix(0.84, 1.18, combed || simple ? 0.5 : COLOR.r) * mix(0.70, 1.0, COLOR.b);
	// Bleached and thinner at the tips.
	color = mix(color, color * vec3(1.25, 1.20, 1.12), COLOR.g * COLOR.g * 0.5);
	// Bright light would turn brown hair orange.
	color = mix(color, vec3(dot(color, vec3(0.35, 0.50, 0.15))), 0.22);
	color = mix(color, mix(hair_color, vec3(0.52, 0.33, 0.23), 0.42), 0.85 * parting);
	if (simple) {
		// UV.x below 0: the hairline, where the hair runs out into the skin.
		near_skin = clamp(-UV.x, 0.0, 1.0);
		color = mix(color, skin_color * SKIN_AT_HAIR, INTO_SKIN * near_skin * near_skin);
	}
	color *= layer > 0.5 && layer < 1.5 ? 0.35 : 1.0;  // lashes
	color *= layer > 3.5 && !FRONT_FACING ? 0.62 : 1.0;  // the inner side, near the neck
	color *= mix(1.0, 0.6, soaked);
	ALBEDO = color;
	NORMAL = n;
	LIGHT_VERTEX = past_the_cap(VERTEX, VIEW_MATRIX);
	ROUGHNESS = 0.8;
	SPECULAR = 0.12 * (1.0 - near_skin);
	BACKLIGHT = (hair_color + 0.010) * vec3(0.16, 0.18, 0.20) * (1.0 - 0.6 * near_skin);
}
