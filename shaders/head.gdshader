shader_type spatial;
// Skin, eyes and teeth of all people. The meshes are shared, the colours belong
// to each person. COLOR on skin: red = hair grows here, green = beard, blue =
// lips, alpha = light in hollows. UV2.x = BodySketch.Stuff,
// plus up to 0.4 on an ear; UV2.y on skin =
// layer of the picture, -1 = inside of the mouth, -2 = teeth. UV of an eye:
// distance from the pupil, 1 = half the ball. See tools/make_faces.py.
render_mode cull_disabled;  // looks into the mouth and behind hidden ears
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray skins : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec3 skin_color : instance_index(1) = vec3(0.56, 0.32, 0.20);
instance uniform vec3 hair_color : instance_index(0) = vec3(0.08, 0.042, 0.022);
instance uniform vec3 eye_color : instance_index(2) = vec3(0.15, 0.19, 0.15);
// x = age, y = shaved beard, over 1 = grown, z = freckles, below 0 = shaved crown, w = how red nose
// and cheeks are, below 0: ears lie hidden under hair or cloth.
instance uniform vec4 traits : instance_index(3) = vec4(0.3, 0.5, 0.3, 1.0);
global uniform float wetness;
// Average colour of the pictures (AVERAGE in tools/people/pictures.py), linear.
const vec3 AVERAGE = vec3(0.552, 0.305, 0.202);
// One layer in metres on the face, roughly.
const vec2 PICTURE_SIZE = vec2(0.52, 0.76);
// Depth of wrinkles and pores: metres for the whole range of light.
const float RELIEF = 0.0009;
varying vec3 lit_pos;
varying flat float stuff;
varying flat float layer;
varying float ear;
varying vec3 strand_way;
#include "include/person_light.gdshaderinc"
#include "include/room.gdshaderinc"
#include "include/figure_surface.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stuff = floor(UV2.x + 0.05) + 0.5;
	ear = fract(UV2.x + 0.05);
	layer = UV2.y;
	if (IN_SHADOW_PASS) {
		// Only a slim core throws a shadow, on the ground and the shoulders: the
		// shadow map is too coarse for a face, hollows are dark in COLOR.
		VERTEX.xz = mix(vec2(0.0, 0.012), VERTEX.xz, 0.62);
	}
}

float grey(vec3 c) {
	return dot(c, vec3(0.35, 0.50, 0.15));
}

vec3 eyeball(vec2 place, float right) {
	const float IRIS = 0.80;
	float r = length(place);
	float q = r / IRIS;
	vec3 white = vec3(0.44, 0.405, 0.375);
	// Pink corners and fine veins.
	float nose = place.x * (right > 0.5 ? -1.0 : 1.0);
	white = mix(white, vec3(0.52, 0.27, 0.21), smoothstep(1.05, 1.75, nose) * 0.8 + smoothstep(1.3, 1.9, r) * 0.25);
	float vein = texture(noise_tex, vec2(atan(place.y, place.x) * 1.1, r * 0.17)).r;
	white = mix(white, vec3(0.52, 0.24, 0.19), smoothstep(0.60, 0.72, vein) * smoothstep(0.9, 1.7, r) * 0.35);
	float around = atan(place.y, place.x);
	float ray = texture(noise_tex, vec2(around * 1.9, q * 0.10)).r * 0.6 + texture(noise_tex, vec2(around * 4.7, q * 0.22 + 0.4)).r * 0.4;
	vec3 iris = eye_color * (0.34 + 0.75 * smoothstep(0.30, 0.70, ray));
	iris = mix(iris, eye_color * vec3(1.3, 0.95, 0.55), smoothstep(0.66, 0.38, q) * 0.5);  // warm around the pupil
	iris *= mix(1.0, 0.20, smoothstep(0.76, 1.0, q));  // dark ring
	// Light falls through the clear dome onto the lower half.
	iris *= 1.0 - 0.6 * place.y / IRIS;
	iris = mix(iris, vec3(0.004), smoothstep(0.46, 0.39, q));
	vec3 color = mix(iris, white, smoothstep(0.92, 1.06, q));
	// The upper lid and its lashes throw a shadow.
	return color * mix(0.32, 1.0, smoothstep(0.72, 0.10, place.y)) * mix(0.80, 1.0, smoothstep(-0.95, -0.60, place.y));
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
		color = eyeball(UV, layer);
		// The sky in the wet eye: a small bright window that is always there.
		vec3 mirrored = reflect(-VIEW, n);
		float window = smoothstep(0.950, 0.978, dot(mirrored, normalize(vec3(-0.38, 0.55, 0.74))));
		color = mix(color, vec3(1.0), window * 0.8);
		ROUGHNESS = 0.10;
		SPECULAR = 0.45;
		AO_LIGHT_AFFECT = 0.0;
	} else if (layer < -0.5) {
		color = layer < -1.5 ? vec3(0.34, 0.29, 0.22) : vec3(0.07, 0.015, 0.012);
		color *= layer < -1.5 ? 0.75 : 0.45;
		ROUGHNESS = 0.3;
		SPECULAR = 0.2;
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
		color = mix(color, color * vec3(1.0, 0.80, 0.80), COLOR.b * 0.6);
		// A shaved beard looks blue-grey through the skin; a grown one hides it.
		float hairs = texture(noise_tex, UV * vec2(167.0, 233.0)).r;
		float grown = traits.y > 1.0 ? smoothstep(0.04, 0.55, COLOR.g + (hairs - 0.5) * 0.9 * COLOR.g) * 0.85 : COLOR.g * traits.y * mix(0.8, 0.66 + 0.28 * smoothstep(0.35, 0.65, hairs), near);
		vec3 shadow = traits.y > 1.0 ? hair_color * vec3(0.80, 0.90, 1.0) * (0.10 + 0.55 * hairs) : mix(color * vec3(0.52, 0.55, 0.60), hair_color * 1.2, 0.35);
		grown *= 1.0 - smoothstep(0.1, 0.5, COLOR.b);
		color = mix(color, shadow, clamp(grown, 0.0, 0.95));
		// Under the hair the skin has its colour, so that no gap shines through.
		float cap = smoothstep(0.08, 0.62, COLOR.r + (hairs - 0.5) * 0.40) * 0.92;
		if (traits.z < 0.0) {
			cap *= 1.0 - 0.85 * smoothstep(0.72, 0.86, COLOR.r);  // a friar's crown is shaved
		}
		color = mix(color, hair_color * vec3(0.80, 0.90, 1.0) * (0.12 + 0.30 * light_here + 0.25 * (hairs - 0.5)), cap);
		// Creases and pores, from the light and dark of the picture.
		const vec2 STEP = vec2(2.2 / 960.0, 2.2 / 1376.0);
		if (near > 0.0) {
			vec2 slope = vec2(grey(texture(skins, vec3(UV + vec2(STEP.x, 0.0), layer)).rgb / AVERAGE), grey(texture(skins, vec3(UV + vec2(0.0, STEP.y), layer)).rgb / AVERAGE)) - light_here;
			slope *= RELIEF * (0.7 + 0.6 * age) / (STEP * PICTURE_SIZE);
			n = bumped(n, VERTEX, UV * PICTURE_SIZE, slope * near * (1.0 - cap));
		}
		BACKLIGHT = mix(vec3(0.046, 0.013, 0.008), hair_color * 0.1, cap);
		ROUGHNESS = mix(0.52, 0.34, max(COLOR.b * 0.9, soaked));
		ROUGHNESS = mix(ROUGHNESS, 0.8, max(cap, traits.y > 1.0 ? grown : 0.0));
		SPECULAR = mix(0.28, 0.01, max(cap, traits.y > 1.0 ? grown : 0.0));
	}
	if (!FRONT_FACING) {
		color = layer < -0.5 ? vec3(0.045, 0.010, 0.008) : skin_color * 0.35;
		SPECULAR = 0.0;
		BACKLIGHT = vec3(0.0);
	}
	ALBEDO = color;
	NORMAL = FRONT_FACING ? n : -n;
	// Last, or its neighbours would lack their slopes.
	if (traits.w < 0.0 && ear > 0.20) {
		discard;
	}
}
