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
const vec3 SKIN_WRAP = vec3(0.16, 0.12, 0.095);
// Skin must not look olive in the shade.
const vec3 SKIN_FILL = vec3(1.22, 0.96, 1.02);
// Skin in full sun must not glow.
const float SKIN_SUN = 0.70;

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
	if (kind == 2) {
		let_in = smoothstep(0.35, 1.0, let_in);  // the shadow of the chin is grainy too
	}
	let_in *= LIGHT_IS_DIRECTIONAL ? under_hat(lit_pos, (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz) : 1.0;
	float turned = dot(NORMAL, LIGHT);
	if (kind == 2 || kind == 3) {
		// The side away from the sun would be speckled by the shadow map.
		let_in *= smoothstep(-0.32, -0.06, turned);
	}
	vec3 incoming = LIGHT_COLOR * let_in * unblocked;
	float facing = clamp(turned, 0.0, 1.0);
	vec3 painted;
	if (kind == 2) {
		vec3 wrapped = clamp((vec3(turned) + SKIN_WRAP) / (1.0 + SKIN_WRAP), 0.0, 1.0);
		painted = wrapped * (0.60 + 0.40 * wrapped) * SKIN_SUN;
	} else if (kind == 3) {
		painted = vec3(clamp(turned * 0.7 + 0.3, 0.0, 1.0));
	} else {
		painted = vec3(mix(facing, smoothstep(0.0, 0.62, facing), 0.45));
	}
	DIFFUSE_LIGHT += incoming * painted / PI;
	DIFFUSE_LIGHT += incoming * BACKLIGHT * (1.0 - facing) / PI;
	float against = clamp(-dot(VIEW, LIGHT), 0.0, 1.0);
	against *= against * against;
	DIFFUSE_LIGHT += incoming * BACKLIGHT * against * 1.6 / PI;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	DIFFUSE_LIGHT += incoming * against * rim * rim * rim * 0.45 / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float up = dot(NORMAL, VIEW_MATRIX[1].xyz) * 0.5 + 0.5;
		float high = clamp(dot(LIGHT, VIEW_MATRIX[1].xyz) * 1.6, 0.0, 1.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * unblocked * (GROUND_BOUNCE * (1.0 - up) * high + SKY_FILL * up) / PI;
		float daylight = clamp(LIGHT_COLOR.r / PI - 0.5, 0.0, 1.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * (1.0 - let_in * unblocked * smoothstep(-0.05, 0.20, turned)) * daylight * mix(SHADE_FILL_BELOW, SHADE_FILL_ABOVE, up) * (kind == 2 ? SKIN_FILL : vec3(1.0)) / PI;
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
		SPECULAR_LIGHT += incoming * beside * clamp(turned + 0.25, 0.0, 1.0) * SPECULAR_AMOUNT * (0.030 * first + 0.45 * ALBEDO * second);
	} else {
		SPECULAR_LIGHT += incoming * facing * SPECULAR_AMOUNT * shine(NORMAL, VIEW, LIGHT, ROUGHNESS);
	}
}
