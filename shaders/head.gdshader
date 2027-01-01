shader_type spatial;
// Skin, eyes and teeth of all people. The meshes are shared, the colours belong
// to each person. COLOR on skin: red = hair grows here, green = beard, blue =
// lips, alpha = light in hollows. UV2.x = BodySketch.Stuff,
// plus up to 0.4 on an ear; UV2.y on skin =
// layer of the picture, -1 = inside of the mouth, -2 = teeth. UV of an eye:
// distance from the pupil, 0.87 = edge of the iris. See tools/make_faces.py.
render_mode cull_disabled;  // looks into the mouth and behind hidden ears
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray skins : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec3 skin_color : instance_index(1) = vec3(0.56, 0.32, 0.20);
instance uniform vec3 hair_color : instance_index(0) = vec3(0.08, 0.042, 0.022);
instance uniform vec3 eye_color : instance_index(2) = vec3(0.15, 0.19, 0.15);
// x = age, y = shaved beard, over 1 = grown, z = freckles, below 0 = shaved crown, w = how red nose
// and cheeks are, below 0: ears lie hidden under hair or cloth.
instance uniform vec4 traits : instance_index(3) = vec4(0.3, 0.5, 0.3, 1.0);
// Turn of the eyes to the left and up, radians; how far the lids are closed; how wide the pupils are.
// Dirt, 0-1, see Figure.soil().
instance uniform float dirt : instance_index(4) = 0.0;
instance uniform vec4 gaze : instance_index(7) = vec4(0.0, 0.0, 0.12, 0.3);
global uniform float wetness;
// Average colour of the pictures (AVERAGE in tools/people/pictures.py), linear.
const vec3 AVERAGE = vec3(0.552, 0.305, 0.202);
// One layer in metres on the face, roughly.
const vec2 PICTURE_SIZE = vec2(0.52, 0.76);
// Depth of wrinkles and pores: metres for the whole range of light.
const float RELIEF = 0.0009;
// How deep the iris lies behind the dome, 1 = 6.8 mm.
const float IRIS_DEPTH = 0.26;
// Radius of the ball, and 1 on its picture, metres.
const float EYE_RADIUS = 0.0159;
const float EYE_UNIT = 0.0068;
// The iris of a painted head is larger by so much.
const float PAINTED_IRIS = 1.34;
// The outer corner of a painted eye lies higher, radians: the lids shade it on this axis.
const float SLANT = 0.105;
// Colour of the skin under a grown beard, beside that of the hair.
const vec3 BEARD_ON_SKIN = vec3(0.64, 0.59, 0.55);
// What is left of the light of the sky on places that look down.
const float MODELLED = 0.48;
// How far behind the face its shadow begins, metres.
const float SHADOW_BACK = 0.16;
varying vec3 lit_pos;
varying flat float stuff;
varying flat float layer;
varying float ear;
varying vec3 strand_way;
#include "include/person_light.gdshaderinc"
#include "include/room.gdshaderinc"
#include "include/figure_surface.gdshaderinc"
#include "include/painted_skin.gdshaderinc"
// Skin next to the hair lies in its shade.
const float BESIDE_HAIR = 0.72;

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stuff = floor(UV2.x + 0.05) + 0.5;
	ear = fract(UV2.x + 0.05);
	layer = UV2.y;
	if (IN_SHADOW_PASS) {
		// Only a slim core throws a shadow, on the ground and the shoulders: the
		// shadow map is too coarse for a face, hollows are dark in COLOR.
		VERTEX.xz = mix(vec2(0.0, 0.012), VERTEX.xz, 0.62);
		// And that core stands further from the light, so that it never reaches its own face as dots.
		VERTEX -= normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz) * SHADOW_BACK;
	}
}

float grey(vec3 c) {
	return dot(c, vec3(0.35, 0.50, 0.15));
}

// place: on the ball, 0 = pupil. deep: the same behind the clear dome, where the
// iris lies. corner: how pink the corner at the nose is.
vec3 eyeball(vec2 place, vec2 deep, float right, float near, float corner) {
	const float IRIS = 0.87;
	float r = length(place);
	float q = length(deep) / IRIS;
	vec3 white = vec3(0.47, 0.435, 0.400);
	// Pink corners and, very near, fine veins.
	white = mix(white, vec3(0.50, 0.25, 0.20), corner * 0.8 + smoothstep(1.8, 2.6, r) * 0.15);
	float vein = texture(noise_tex, vec2(atan(place.y, place.x) * 1.1, r * 0.17)).r;
	white = mix(white, vec3(0.52, 0.26, 0.21), smoothstep(0.62, 0.74, vein) * smoothstep(1.2, 2.2, r) * 0.22 * near);
	float around = atan(deep.y, deep.x);
	float ray = texture(noise_tex, vec2(around * 1.9, q * 0.10)).r * 0.6 + texture(noise_tex, vec2(around * 4.7 + q * 0.3, q * 0.45 + 0.4)).r * 0.4;
	vec3 iris = eye_color * (0.52 + 0.42 * smoothstep(0.25, 0.75, ray) * near);
	iris = mix(iris, eye_color * vec3(1.25, 0.95, 0.65), smoothstep(0.72, 0.40, q) * 0.4);  // warm around the pupil
	// Light from above falls through the dome onto the lower half.
	iris *= 1.0 - 0.75 * deep.y / IRIS;
	iris *= mix(1.0, 0.30, smoothstep(0.70, 1.0, q));  // soft dark ring
	float pupil = 0.33 + 0.12 * gaze.w;
	iris = mix(iris, vec3(0.003), smoothstep(pupil + 0.05, pupil - 0.03, q));
	return mix(iris, white, smoothstep(0.90, 1.10, length(place) / IRIS));
}

// OPENING: COLOR of an eye = height above and below the pupil in cm, half width
// in 2 cm, middle to the outside in cm + 0.5. Returns distance to the upper and
// lower lid and the place between the corners (-1 to 1); 1 = UNIT metres. place: on the eye without its turn.
vec3 between_lids(vec2 place, float right, vec4 open, float slant) {
	const float UNIT = EYE_UNIT;
	vec2 there = place;
	there.x *= right > 0.5 ? 1.0 : -1.0;
	there = vec2(there.x * cos(slant) + there.y * sin(slant), there.y * cos(slant) - there.x * sin(slant));
	float across = clamp((there.x * UNIT - (open.a - 0.5) * 0.01) / (open.b * 0.02), -1.0, 1.0);
	float arch = 1.0 - across * across;
	float below = (-open.g * 0.01 / UNIT - 0.04) * arch - 0.13;
	float above = mix(open.r * 0.01 / UNIT * arch, below, clamp(gaze.z, 0.0, 1.0));
	return vec3(above - there.y, there.y - below, across);
}

void fragment() {
	int kind = int(stuff);
	vec3 n = NORMAL;
	float near = 1.0 - smoothstep(1.5, 5.0, length(VERTEX));
	float soaked = wetness * (in_room(lit_pos) ? 0.4 : 1.0);
	vec3 color;
	strand_way = vec3(0.0, 1.0, 0.0);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.45;
	if (kind == 4) {
		// Painted heads (layer 2 and 3): the ball stays, only the iris wanders.
		bool still = layer > 1.5;
		float right = still ? layer - 2.0 : layer;
		vec2 place = still ? (UV - vec2(-gaze.x, gaze.y) * EYE_RADIUS / EYE_UNIT) / PAINTED_IRIS : UV;
		float to_nose = UV.x * (right > 0.5 ? -1.0 : 1.0);
		// The iris lies behind the clear dome: looked at from the side it shifts.
		vec3 across = cross(dFdy(VERTEX), n);
		vec3 down = cross(n, dFdx(VERTEX));
		vec3 to_right = across * dFdx(UV.x) + down * dFdy(UV.x);
		vec3 to_top = across * dFdx(UV.y) + down * dFdy(UV.y);
		float size = max(max(dot(to_right, to_right), dot(to_top, to_top)), 1e-20);
		vec2 aside = vec2(dot(VIEW, to_right), dot(VIEW, to_top)) * inversesqrt(size);
		vec2 deep = place - aside * IRIS_DEPTH / max(dot(VIEW, n), 0.45) * near;
		color = eyeball(place, deep, right, near, still ? 0.6 * smoothstep(1.95, 2.35, to_nose) : smoothstep(1.55, 2.10, to_nose));
		vec3 lids = between_lids(still ? UV : UV + vec2(-gaze.x, gaze.y) * EYE_RADIUS / EYE_UNIT, right, COLOR, still ? SLANT : 0.0);
		float shade = mix(0.30, 1.0, smoothstep(-0.05, 0.62, lids.x)) * mix(0.72, 1.0, smoothstep(0.0, 0.22, lids.y));
		shade *= 1.0 - (still ? 0.22 : 0.32) * lids.z * lids.z;
		// The lashes: a dark line that also far away draws the eye.
		shade *= mix(0.45, 1.0, smoothstep(0.02, 0.16, lids.x));
		color *= shade;
		// Tears stand on the edge of the lower lid.
		color += vec3(0.16) * near * smoothstep(0.10, 0.05, lids.y) * smoothstep(-0.03, 0.02, lids.y) * (1.0 - lids.z * lids.z);
		// light() needs to know how much of a highlight the lid leaves.
		strand_way = vec3(smoothstep(0.04, 0.16, lids.x), 0.0, 0.0);
		// From the side a painted eye would only mirror the sky.
		ROUGHNESS = still ? mix(0.55, 0.10, smoothstep(0.35, 0.80, dot(VIEW, n))) : 0.10;
		SPECULAR = 0.45;
		AO = 1.0;
		AO_LIGHT_AFFECT = 0.0;
	} else if (layer < -0.5) {
		// Teeth, tongue (UV.x = 1), and the soft red inside of the mouth: never a black hole.
		bool teeth = layer < -1.5 && UV.x < 0.5;
		bool tongue = layer < -1.5 && !teeth;
		color = teeth ? vec3(0.56, 0.50, 0.42) : tongue ? vec3(0.40, 0.170, 0.145) : vec3(0.150, 0.050, 0.042);
		BACKLIGHT = teeth ? vec3(0.05, 0.04, 0.03) : vec3(0.045, 0.016, 0.013);
		AO = 1.0;
		ROUGHNESS = 0.6;  // no blue sky in the shade of the mouth
		SPECULAR = 0.05;
		AO_LIGHT_AFFECT = 0.0;
	} else if (layer > 8.0) {
		strand_way.x = 1.0;  // light() paints it softer
		// Painted head: even skin. COLOR.b = warmth of cheeks, nose and ears, UV = place on the lips.
		color = painted_skin(skin_color, COLOR.b * clamp(abs(traits.w), 0.0, 1.5));
		if (traits.y > 1.0) {
			// Under a grown beard its colour runs out softly beyond its edge.
			color = mix(color, hair_color * BEARD_ON_SKIN, smoothstep(0.12, 0.85, COLOR.g) * 0.55);
		} else {
			color = mix(color, mix(color * vec3(0.62, 0.66, 0.72), hair_color, 0.2), smoothstep(0.05, 0.9, COLOR.g) * traits.y * 0.42);
		}
		float x = min(abs(UV.x), 1.0);
		float edge = UV.y > 0.0 ? pow(1.0 - pow(x, 1.5), 0.95) - 0.22 * exp(-x * x * 45.0) + 0.10 * exp(-(x - 0.30) * (x - 0.30) * 40.0) : pow(1.0 - pow(x, 2.2), 0.8);
		float lip = smoothstep(0.16, -0.14, abs(UV.y) - edge) * step(abs(UV.x), 1.0);
		// Close to the skin on men, a little fresher on women; the upper lip lies in its own shade.
		float womanly = step(traits.y, 0.05);
		color = mix(color, color * mix(vec3(0.94, 0.62, 0.60), vec3(0.96, 0.50, 0.51), womanly) * (UV.y > 0.0 ? 0.86 : 1.02), lip * mix(0.72, 0.85, womanly));
		// One calm line between the lips.
		color *= mix(vec3(1.0), vec3(0.42, 0.28, 0.27), smoothstep(0.15, 0.02, abs(UV.y)) * smoothstep(1.10, 0.80, abs(UV.x)));
		// Old skin is paler.
		color = old_skin(color, traits.x);
		// Soft warm shade below nose and jaw.
		color *= mix(vec3(0.80, 0.75, 0.73), vec3(1.0), smoothstep(0.30, 0.85, COLOR.a));
		// A soft tone, no single hairs.
		float under_hair = smoothstep(0.50, 0.95, COLOR.r) * step(-1.5, traits.z);  // below -1.5: bald
		under_hair *= traits.z < 0.0 ? 1.0 - 0.85 * smoothstep(0.92, 0.98, COLOR.r) : 1.0;  // a friar's crown is shaved
		// Toned down like the hair itself; skin is lit warmer, that is taken off again.
		vec3 on_skin = mix(hair_color, vec3(dot(hair_color, vec3(0.35, 0.50, 0.15))), 0.22) * vec3(0.94, 1.0, 1.04);
		color = mix(color, on_skin * 1.02, under_hair);
		BACKLIGHT = mix(PAINTED_GLOW, hair_color * 0.1, under_hair);
		ROUGHNESS = mix(mix(PAINTED_ROUGH, 0.50, lip), 0.40, soaked);
		SPECULAR = mix(mix(PAINTED_SHINE, 0.30, lip), 0.02, under_hair);
		if (dirt > 0.0) {
			soiled(color, UV * vec2(0.020, 0.0066), dirt, noise_tex);
		}
		// The sky lights from above: soft shade below brows, nose, lips and chin, also on a grey day.
		float to_sky = dot(n, VIEW_MATRIX[1].xyz);
		AO = mix(1.0, COLOR.a, 0.75) * mix(MODELLED, 1.0, smoothstep(-0.75, 0.30, to_sky)) * sky_under_hat(lit_pos);
		AO *= mix(1.0, BESIDE_HAIR, smoothstep(0.0, 0.5, COLOR.r) * step(0.0, traits.z));
		AO_LIGHT_AFFECT = 0.30;
	} else {
		vec3 photo = texture(skins, vec3(UV, layer)).rgb / AVERAGE;
		float light_here = grey(photo);
		float age = traits.x;
		float mottled = texture(noise_tex, UV * vec2(3.0, 4.4)).r - 0.5;
		color = skin_color * photo;
		// More or less blood than in the picture.
		float redness = photo.r / max(light_here, 0.05) - 1.0;
		color *= mix(vec3(1.0), vec3(1.02, 0.86, 0.82), clamp((abs(traits.w) - 0.8) * 1.2 + mottled * 0.5, -0.6, 1.0) * clamp(0.5 + redness * 3.0, 0.0, 1.0));
		float spots = smoothstep(0.52, 0.78, texture(noise_tex, UV * vec2(41.0, 57.0)).r) * smoothstep(0.38, 0.66, texture(noise_tex, UV * vec2(4.0, 5.0) + 0.3).r);
		color *= mix(vec3(1.0), vec3(0.76, 0.62, 0.52), spots * clamp(traits.z * 1.1 + age * 0.15, 0.0, 0.8) * (1.0 - min(COLOR.r * 1.4, 1.0)));
		// Old skin is paler than in the picture.
		color = mix(color, vec3(grey(color)) * vec3(1.35, 0.90, 0.68), 0.45 * smoothstep(0.5, 1.0, age));
		// Lips: only a little more colour than nature gives.
		color = mix(color, color * vec3(1.0, 0.84, 0.83), smoothstep(0.1, 1.0, COLOR.b) * 0.45);
		// A shaved beard looks blue-grey through the skin; a grown one hides it.
		float hairs = texture(noise_tex, UV * vec2(167.0, 233.0)).r;
		float grown = traits.y > 1.0 ? smoothstep(0.04, 0.55, COLOR.g + (hairs - 0.5) * 0.9 * COLOR.g) * 0.85 : COLOR.g * traits.y * mix(0.8, 0.66 + 0.28 * smoothstep(0.35, 0.65, hairs), near);
		vec3 shadow = traits.y > 1.0 ? hair_color * vec3(0.80, 0.90, 1.0) * (0.10 + 0.55 * hairs) : mix(color * vec3(0.52, 0.55, 0.60), hair_color * 1.2, 0.35);
		grown *= 1.0 - smoothstep(0.1, 0.5, COLOR.b);
		color = mix(color, shadow, clamp(grown, 0.0, 0.95));
		// Under the hair the skin has its colour, so that no gap shines through.
		float cap = smoothstep(0.02, 0.80, COLOR.r + (hairs - 0.5) * 0.34) * 0.92;
		if (traits.z < 0.0) {
			cap *= 1.0 - 0.85 * smoothstep(0.72, 0.86, COLOR.r);  // a friar's crown is shaved
		}
		color = mix(color, hair_color * vec3(0.80, 0.90, 1.0) * (0.26 + 0.34 * light_here + 0.25 * (hairs - 0.5)), cap);
		// Creases and pores, from the light and dark of the picture.
		const vec2 STEP = vec2(2.2 / 960.0, 2.2 / 1376.0);
		if (near > 0.0) {
			vec2 slope = vec2(grey(texture(skins, vec3(UV + vec2(STEP.x, 0.0), layer)).rgb / AVERAGE), grey(texture(skins, vec3(UV + vec2(0.0, STEP.y), layer)).rgb / AVERAGE)) - light_here;
			slope *= RELIEF * (0.7 + 0.6 * age) / (STEP * PICTURE_SIZE);
			n = bumped(n, VERTEX, UV * PICTURE_SIZE, slope * near * (1.0 - cap));
		}
		BACKLIGHT = mix(vec3(0.046, 0.013, 0.008), hair_color * 0.1, cap);
		// Forehead, nose and lower lip shine a little more than the cheeks.
		float oily = smoothstep(0.075, 0.030, abs(UV.y - 0.5)) * smoothstep(0.30, 0.36, UV.x) * smoothstep(0.545, 0.515, UV.x);
		ROUGHNESS = mix(0.56 - 0.09 * oily * near, 0.40, max(COLOR.b * 0.9, soaked));
		ROUGHNESS = mix(ROUGHNESS, 0.8, max(cap, traits.y > 1.0 ? grown : 0.0));
		SPECULAR = mix(0.28, 0.01, max(cap, traits.y > 1.0 ? grown : 0.0));
	}
	if (!FRONT_FACING) {
		color = layer < -0.5 ? vec3(0.13, 0.034, 0.028) : skin_color * 0.35;
		SPECULAR = 0.0;
		BACKLIGHT = vec3(0.0);
	}
	ALBEDO = color;
	EMISSION = in_room(lit_pos) ? color * ROOM_FILL * (kind == 4 ? 0.5 : 1.0) : vec3(0.0);
	NORMAL = FRONT_FACING ? n : -n;
	LIGHT_VERTEX = past_the_cap(VERTEX, VIEW_MATRIX);
	// Last, or its neighbours would lack their slopes.
	if (traits.w < 0.0 && ear > 0.20) {
		discard;
	}
}
