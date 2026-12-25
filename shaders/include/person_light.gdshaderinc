// light() for people. Like surface_light.gdshaderinc, but skin lets light in:
// where it turns away from the sun it glows red before it gets dark, and hair
// shines in a band across its strands.
// Needs: varying vec3 lit_pos (world), varying flat float stuff (BodySketch.Stuff
// + 0.5), varying vec3 strand_way (view space, set in fragment()).
#include "sun_light.gdshaderinc"

const vec3 GROUND_BOUNCE = vec3(0.155, 0.112, 0.058);
const vec3 SKY_FILL = vec3(0.020, 0.036, 0.082);
const vec3 SHADE_FILL_ABOVE = vec3(0.092, 0.135, 0.122);
const vec3 SHADE_FILL_BELOW = vec3(0.115, 0.098, 0.066);
// How far light creeps around the edge in skin: red far, blue hardly.
const vec3 SKIN_WRAP = vec3(0.21, 0.13, 0.09);
const vec3 PAINTED_WRAP = vec3(0.56, 0.48, 0.44);
const vec3 PAINTED_FILL = vec3(1.92, 1.36, 1.10);
// Skin must not look olive in the shade.
const vec3 SKIN_FILL = vec3(1.24, 0.98, 0.92);
// The blue sky on skin: warmer than on cloth, or it turns purple.
const vec3 SKIN_SKY = vec3(1.18, 1.00, 0.78);
// Skin in full sun must not glow.
const float SKIN_SUN = 0.70;
const float PAINTED_SUN = 0.66;
// How far their shade stays free of a red evening sky.
const float PAINTED_CALM = 0.46;
// The same under the deepest red.
const float PAINTED_CALM_RED = 0.74;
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
instance uniform vec4 brim : instance_index(5) = vec4(0.0);
instance uniform vec3 brim_up : instance_index(6) = vec3(0.0, 1.0, 0.0);

float under_hat(vec3 p, vec3 to_sun) {
	float climb = dot(to_sun, brim_up);
	float way = dot(brim.xyz - p, brim_up) / (abs(climb) + 0.0001) * sign(climb);
	// The forehead reaches a little into the hat.
	float into = dot(p - brim.xyz, brim_up);
	if (brim.w == 0.0 || climb < 0.05 || into > 0.035) {
		return 1.0;
	}
	way = max(way, 0.0);
	float off = length(p + to_sun * way - brim.xyz) / brim.w;
	return smoothstep(0.90 - way * 0.12, 1.02 + way * 0.12, off);
}

float shine(vec3 n, vec3 v, vec3 l, float rough) {
	vec3 halfway = normalize(v + l);
	float a = max(rough * rough, 0.003);
	float nh = clamp(dot(n, halfway), 0.0, 1.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float fresnel = 0.04 + 0.96 * pow(1.0 - clamp(dot(l, halfway), 0.0, 1.0), 5.0);
	return fresnel * min(a * a / (PI * d * d), 60.0) * 0.25;
}

void light() {
	int kind = int(stuff);
	kind = kind == 10 ? 2 : kind;  // hands are skin
	float unblocked = LIGHT_IS_DIRECTIONAL ? light_reaches(lit_pos) : 1.0;
	// The soft shadow of a hat is grainy: share it among four pixels.
	vec2 odd = mod(floor(FRAGCOORD.xy), 2.0) - 0.5;
	float let_in = clamp(ATTENUATION - odd.x * dFdx(ATTENUATION) - odd.y * dFdy(ATTENUATION), 0.0, 1.0);
	// Only for sun and moon: with a fire or lantern ATTENUATION also holds the distance.
	if (kind == 2 && LIGHT_IS_DIRECTIONAL) {
		let_in = smoothstep(0.35, 1.0, let_in);  // the shadow of the chin is grainy too
	}
	let_in *= LIGHT_IS_DIRECTIONAL ? under_hat(lit_pos, (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz) : 1.0;
	float turned = dot(NORMAL, LIGHT);
	if (kind == 2 || kind == 3) {
		// The side away from the sun would be speckled by the shadow map.
		// Light creeps far through hair: no hard line from lock to lock.
		let_in *= kind == 3 ? smoothstep(-0.55, 0.30, turned) : mix(smoothstep(-0.32, -0.06, turned), smoothstep(-0.60, 0.05, turned), strand_way.x);
	}
	if (kind == 4) {
		// One small spark in both eyes, on the side of the light; in the shade the
		// bright sky, faintly. strand_way.x: what the lid leaves of it.
		// A high sun would be mirrored under the lid: count its height only in part.
		vec3 up = VIEW_MATRIX[1].xyz;
		vec3 from = normalize(LIGHT + VIEW * 1.3 + up * (0.12 - 0.72 * max(dot(LIGHT, up), 0.0)));
		float spark = smoothstep(0.9965, 0.9984, dot(NORMAL, normalize(from + VIEW))) * strand_way.x;
		SPECULAR_LIGHT += LIGHT_COLOR * spark * (LIGHT_IS_DIRECTIONAL ? mix(0.07, 0.36, let_in * unblocked) : 0.42 * let_in);
	}
	vec3 incoming = LIGHT_COLOR * let_in * unblocked;
	float facing = clamp(turned, 0.0, 1.0);
	vec3 painted;
	if (kind == 2) {
		// strand_way.x = 1: painted head. A broad soft edge without the red line.
		vec3 wrap = mix(SKIN_WRAP, PAINTED_WRAP, strand_way.x);
		vec3 wrapped = clamp((vec3(turned) + wrap) / (1.0 + wrap), 0.0, 1.0);
		painted = wrapped * (0.60 + 0.40 * wrapped) * mix(SKIN_SUN, PAINTED_SUN, strand_way.x);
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
	if (LIGHT_IS_DIRECTIONAL) {
		// The open sky stays blue when the sun is low and red: skin and hair keep cool shade.
		float bright = dot(LIGHT_COLOR, vec3(0.35, 0.50, 0.15));
		float calm = mix(PAINTED_CALM, PAINTED_CALM_RED, smoothstep(5.0, 11.0, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.01)));
		vec3 sky = kind == 2 || kind == 3 ? mix(LIGHT_COLOR, bright * vec3(0.92, 0.97, 1.22), (kind == 2 ? mix(0.35, calm, strand_way.x) : 0.46) * smoothstep(1.4, 3.0, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.01))) : LIGHT_COLOR;
		float up = dot(NORMAL, VIEW_MATRIX[1].xyz) * 0.5 + 0.5;
		float high = clamp(dot(LIGHT, VIEW_MATRIX[1].xyz) * 1.6, 0.0, 1.0);
		DIFFUSE_LIGHT += sky * unblocked * (GROUND_BOUNCE * (1.0 - up) * high + SKY_FILL * (kind == 2 ? SKIN_SKY : vec3(1.0)) * up) / PI;
		float daylight = clamp(LIGHT_COLOR.r / PI - 0.5, 0.0, 1.0);
		DIFFUSE_LIGHT += sky * (1.0 - let_in * unblocked * smoothstep(-0.05, 0.20, turned)) * daylight * mix(SHADE_FILL_BELOW, SHADE_FILL_ABOVE, up) * (kind == 2 ? mix(SKIN_FILL, PAINTED_FILL, strand_way.x) : vec3(1.0)) / PI;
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
