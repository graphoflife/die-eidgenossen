// light() for people. Like surface_light.gdshaderinc, but skin lets light in:
// where it turns away from the sun it glows red before it gets dark, and hair
// shines in a band across its strands.
// Needs: varying vec3 lit_pos (world), varying flat float stuff (BodySketch.Stuff
// + 0.5), varying vec3 strand_way (view space, set in fragment()).
#include "sun_light.gdshaderinc"

const vec3 GROUND_BOUNCE = vec3(0.155, 0.112, 0.058);
const vec3 SKY_FILL = vec3(0.020, 0.036, 0.082);
const vec3 SHADE_FILL_ABOVE = vec3(0.112, 0.158, 0.150);
const vec3 SHADE_FILL_BELOW = vec3(0.066, 0.056, 0.038);
// In the shade the side towards the sun is a little brighter than the other one: so faces and clothes keep their form.
const vec2 SHADE_SIDES = vec2(0.72, 1.28);
// The open sky draws a soft light edge in the shade.
const vec3 SKY_EDGE = vec3(0.150, 0.210, 0.290);
const vec3 SKY_EDGE_SKIN = vec3(0.230, 0.225, 0.240);
const float SKY_ON_HAIR = 0.90;
// What reaches a face from the sky below the brim of a hat.
const float UNDER_BRIM = 0.62;
// How far light creeps around the edge in skin: red far, blue hardly.
const vec3 SKIN_WRAP = vec3(0.21, 0.13, 0.09);
const vec3 PAINTED_WRAP = vec3(0.34, 0.32, 0.31);
// The shade of day, and that of a low sun.
const vec3 PAINTED_FILL = vec3(1.00, 1.10, 1.34);
const vec3 PAINTED_FILL_LOW = vec3(1.66, 1.36, 1.40);
// Skin must not look olive in the shade.
const vec3 SKIN_FILL = vec3(1.24, 0.98, 0.92);
// The blue sky on skin: warmer than on cloth, or it turns purple.
const vec3 SKIN_SKY = vec3(1.18, 1.00, 0.78);
// Skin in full sun must not glow.
const float SKIN_SUN = 0.70;
const float PAINTED_SUN = 0.50;
// Skin stays warm under a grey or blue sky: its colour itself is warmer, and in the light of sun, moon and fire that is taken off again.
const vec3 SKIN_WARM = vec3(1.10, 1.00, 0.87);
const vec3 SKIN_WARM_SUN = vec3(0.92, 1.00, 1.14);
// How far their shade stays free of a red evening sky.
const float PAINTED_CALM = 0.46;
// The same under the deepest red.
const float PAINTED_CALM_RED = 0.74;
// Below the first share of sun a place on cloth lies in the shade, over the second one in the light.
const vec2 GRAIN = vec2(0.80, 1.00);
// Round forms of hair close behind the head show the grains most.
const vec2 GRAIN_HAIR = vec2(0.80, 1.00);
// A face in the soft shadow of a cap.
const vec2 GRAIN_SKIN = vec2(0.72, 1.00);
// Low sun: a golden edge on skin and hair, and the glow of the sky on its side,
// which is still there when a mountain hides the sun.
const vec3 GOLDEN = vec3(1.00, 0.80, 0.52);
const float EDGE_SKIN = 0.95;
const float EDGE_HAIR = 0.70;
const float SKY_GLOW = 0.13;
// What walls and faces give back in a room: skin keeps some warmth away from the fire.
const vec3 ROOM_FILL = vec3(0.100, 0.066, 0.038);

// The brim of a hat as a round disc: middle and radius, and its upward side.
// The shadow map alone is too coarse for something so close to the face.
// Radius below 0: a cap. Its shadow would be nothing but grains, so head and hair look past it.
instance uniform vec4 brim : instance_index(5) = vec4(0.0);
instance uniform vec3 brim_up : instance_index(6) = vec3(0.0, 1.0, 0.0);

global uniform vec3 sun_dir;
const float PAST_THE_CAP = 0.40;

// Place in view space where the light of the sun is asked for.
vec3 past_the_cap(vec3 place, mat4 view) {
	return brim.w < 0.0 ? place + mat3(view) * sun_dir * PAST_THE_CAP : place;
}

float under_hat(vec3 p, vec3 to_sun) {
	float climb = dot(to_sun, brim_up);
	float way = dot(brim.xyz - p, brim_up) / (abs(climb) + 0.0001) * sign(climb);
	// The forehead reaches a little into the hat.
	float into = dot(p - brim.xyz, brim_up);
	if (brim.w <= 0.0 || climb < 0.05 || into > 0.035) {
		return 1.0;
	}
	way = max(way, 0.0);
	float off = length(p + to_sun * way - brim.xyz) / brim.w;
	return smoothstep(0.90 - way * 0.12, 1.02 + way * 0.12, off);
}

// The same for the light of the open sky.
float sky_under_hat(vec3 p) {
	return mix(UNDER_BRIM, 1.0, under_hat(p, brim_up));
}

float shine(vec3 n, vec3 v, vec3 l, float rough) {
	vec3 halfway = normalize(v + l);
	float a = max(rough * rough, 0.003);
	float nh = clamp(dot(n, halfway), 0.0, 1.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float fresnel = 0.04 + 0.96 * pow(1.0 - clamp(dot(l, halfway), 0.0, 1.0), 5.0);
	return fresnel * min(a * a / (PI * d * d), 60.0) * 0.25;
}

// On painted skin the light of the shade begins as slowly as the sun fades, over the same broad band. When it began
// earlier a bright rim and a steep drop lay on every cheek, round the chin, like the edge of a mask.
const vec2 FADE_SUN = vec2(-0.90, 0.50);
const vec2 FADE_SHADE = vec2(-0.50, 1.00);

void light() {
	int kind = int(stuff);
	kind = kind == 10 ? 2 : kind;  // hands are skin
	float unblocked = LIGHT_IS_DIRECTIONAL ? light_reaches(lit_pos) : 1.0;
	// The soft shadow of a hat is grainy: share it among four pixels.
	vec2 odd = mod(floor(FRAGCOORD.xy), 2.0) - 0.5;
	float let_in = clamp(ATTENUATION - odd.x * dFdx(ATTENUATION) - odd.y * dFdy(ATTENUATION), 0.0, 1.0);
	// Only for sun and moon: with a fire or lantern ATTENUATION also holds the distance.
	if (LIGHT_IS_DIRECTIONAL) {
		if (kind != 2 && kind != 4) {
			// Cloth and hair: the mean of this pixel and its two neighbours, exact ones, so that no single lit pixel is left.
			let_in = ATTENUATION - (2.0 * odd.x * dFdxFine(ATTENUATION) + 2.0 * odd.y * dFdyFine(ATTENUATION)) / 3.0;
		}
		// In a soft shadow single samples are lit: they would lie on skin and cloth as grains.
		let_in = kind == 2 ? smoothstep(GRAIN_SKIN.x, GRAIN_SKIN.y, let_in) : kind == 3 ? smoothstep(GRAIN_HAIR.x, GRAIN_HAIR.y, let_in) : smoothstep(GRAIN.x, GRAIN.y, let_in);
	}
	let_in *= LIGHT_IS_DIRECTIONAL ? under_hat(lit_pos, (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz) : 1.0;
	float turned = dot(NORMAL, LIGHT);
	if (kind == 2 || kind == 3) {
#ifdef TURNED_TO_THE_HEAD
		let_in *= LIGHT_IS_DIRECTIONAL ? smoothstep(0.38, 0.62, outwards) : 1.0;
#endif
		// The side away from the sun would be speckled by the shadow map.
		// Light creeps far through hair: no hard line from lock to lock.
		let_in *= kind == 3 ? smoothstep(-0.55, 0.30, turned) : mix(smoothstep(-0.32, -0.06, turned), smoothstep(FADE_SUN.x, FADE_SUN.y, turned), strand_way.x);
	}
	if (LIGHT_IS_DIRECTIONAL && kind != 2 && kind != 3 && kind != 4) {
		// Cloth that turns away from the sun lies in its own shade: no grains there either.
		let_in *= smoothstep(-0.12, 0.16, turned);
	}
	if (kind == 4) {
		// One small spark in both eyes, on the side of the light; in the shade the
		// bright sky, faintly. strand_way.x: what the lid leaves of it.
		// A high sun would be mirrored under the lid: count its height only in part.
		vec3 up = VIEW_MATRIX[1].xyz;
		float seen = LIGHT_IS_DIRECTIONAL ? let_in * unblocked : 1.0;
		vec3 from = normalize(mix(vec3(0.45 * (LIGHT.x < 0.0 ? -1.0 : 1.0), 0.0, 0.0) + up * 0.20, LIGHT + up * (0.12 - 0.72 * max(dot(LIGHT, up), 0.0)), seen) + VIEW * 1.3);
		float spark = smoothstep(0.9965, 0.9984, dot(NORMAL, normalize(from + VIEW))) * strand_way.x;
		SPECULAR_LIGHT += LIGHT_COLOR * spark * (LIGHT_IS_DIRECTIONAL ? mix(0.17, 0.36, seen) : 0.42 * let_in);
	}
	vec3 incoming = LIGHT_COLOR * let_in * unblocked;
	float facing = clamp(turned, 0.0, 1.0);
	vec3 painted;
	if (kind == 2) {
		// strand_way.x = 1: painted head. A broad soft edge without the red line.
		vec3 wrap = mix(SKIN_WRAP, PAINTED_WRAP, strand_way.x);
		vec3 wrapped = clamp((vec3(turned) + wrap) / (1.0 + wrap), 0.0, 1.0);
		painted = wrapped * (0.60 + 0.40 * wrapped) * mix(SKIN_SUN, PAINTED_SUN, strand_way.x) * SKIN_WARM_SUN;
	} else if (kind == 3) {
		painted = vec3(clamp(turned * 0.7 + 0.3, 0.0, 1.0));
	} else {
		painted = vec3(mix(facing, smoothstep(0.0, 0.62, facing), 0.45));
	}
	DIFFUSE_LIGHT += incoming * painted / PI;
	DIFFUSE_LIGHT += incoming * BACKLIGHT * (1.0 - facing) / PI;
	float against = clamp(-dot(VIEW, LIGHT), 0.0, 1.0);
	against *= against * against;
	DIFFUSE_LIGHT += incoming * BACKLIGHT * against * (kind == 2 ? 0.8 : 1.6) / PI;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	DIFFUSE_LIGHT += incoming * against * rim * rim * rim * 0.45 / PI;
	if (LIGHT_IS_DIRECTIONAL && (kind == 3 || kind == 2 && strand_way.x > 0.5)) {
		float low = smoothstep(1.25, 2.4, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.01));
		vec3 gold = dot(LIGHT_COLOR, vec3(0.5, 0.4, 0.1)) * GOLDEN;
		float edge = rim * rim * smoothstep(-0.35, 0.45, turned) * smoothstep(0.75, -0.35, dot(VIEW, LIGHT));
		DIFFUSE_LIGHT += gold * low * edge * (kind == 2 ? EDGE_SKIN : EDGE_HAIR * 2.0) * mix(0.30, 1.0, let_in) * mix(0.35, 1.0, unblocked) / PI;
		DIFFUSE_LIGHT += gold * low * SKY_GLOW * smoothstep(-0.8, 1.0, turned) / PI;
	}
	bool painted_skin = kind == 2 && strand_way.x > 0.5;
	if (LIGHT_IS_DIRECTIONAL) {
		// The open sky stays blue when the sun is low and red: skin and hair keep cool shade.
		float bright = dot(LIGHT_COLOR, vec3(0.35, 0.50, 0.15));
		float calm = mix(PAINTED_CALM, PAINTED_CALM_RED, smoothstep(5.0, 11.0, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.01)));
		vec3 sky = kind == 2 || kind == 3 ? mix(LIGHT_COLOR, bright * vec3(0.92, 0.97, 1.22), (kind == 2 ? mix(0.35, calm, strand_way.x) : 0.46) * smoothstep(1.4, 3.0, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.01))) : LIGHT_COLOR;
		float up = dot(NORMAL, VIEW_MATRIX[1].xyz) * 0.5 + 0.5;
		float high = clamp(dot(LIGHT, VIEW_MATRIX[1].xyz) * 1.6, 0.0, 1.0);
		DIFFUSE_LIGHT += sky * unblocked * (GROUND_BOUNCE * (kind == 2 ? SKIN_WARM_SUN : vec3(1.0)) * (1.0 - up) * high + SKY_FILL * (kind == 2 ? SKIN_SKY : vec3(1.0)) * up) / PI;
		float daylight = clamp(LIGHT_COLOR.r / PI - 0.5, 0.0, 1.0);
		float in_shade = 1.0 - let_in * unblocked;
		if (kind != 4) {
			DIFFUSE_LIGHT += sky * in_shade * daylight * rim * rim * smoothstep(0.30, 0.75, up) * (kind == 2 ? SKY_EDGE_SKIN : SKY_EDGE) / PI;
		}
		if (kind == 3) {
			// The bright sky lies as a soft band over the hair, also in the shade.
			float across = dot(normalize(strand_way), normalize(VIEW + VIEW_MATRIX[1].xyz * 1.1));
			SPECULAR_LIGHT += sky * in_shade * daylight * ALBEDO * SKY_ON_HAIR * pow(max(1.0 - across * across, 0.0), 10.0) * smoothstep(0.35, 0.80, up) / PI;
		}
		DIFFUSE_LIGHT += mix(SHADE_SIDES.x, SHADE_SIDES.y, 0.5 + 0.5 * turned) * sky * (1.0 - let_in * unblocked * (painted_skin ? smoothstep(FADE_SHADE.x, FADE_SHADE.y, turned) : smoothstep(-0.05, 0.20, turned))) * daylight * mix(SHADE_FILL_BELOW, SHADE_FILL_ABOVE, up) * (kind == 2 ? mix(SKIN_FILL, mix(PAINTED_FILL, PAINTED_FILL_LOW, smoothstep(1.25, 2.4, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.01))), strand_way.x) : vec3(1.0)) / PI;
	}
	if (kind == 3) {
		// Two bands: a white one and a deeper one in the colour of the hair.
		vec3 halfway = normalize(VIEW + LIGHT);
		float along = dot(normalize(strand_way + NORMAL * 0.10), halfway);
		float below = dot(normalize(strand_way - NORMAL * 0.12), halfway);
		float first = pow(max(1.0 - along * along, 0.0), 60.0);
		float second = pow(max(1.0 - below * below, 0.0), 14.0);
		// Against the light the band would be everywhere at once and glitter.
		float beside = smoothstep(-0.75, 0.10, dot(VIEW, LIGHT));
		SPECULAR_LIGHT += incoming * beside * clamp(turned + 0.25, 0.0, 1.0) * SPECULAR_AMOUNT * ((LIGHT_IS_DIRECTIONAL ? 0.014 : 0.006) * first + 0.45 * ALBEDO * second);
	} else if (kind != 4) {
		SPECULAR_LIGHT += incoming * facing * SPECULAR_AMOUNT * shine(NORMAL, VIEW, LIGHT, ROUGHNESS);
	}
}
