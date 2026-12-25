// What stands on the fields in each season, shared by fields.gdshader and
// crops.gdshader. Numbers as in FieldsPlan.Crop. Needs: season, noise.
global uniform vec4 season;  // spring, summer, autumn, winter
uniform float painted_look = 0.0;  // 1 = deeper gold of the ripe grain, see plant_style.gd
const vec3 DEEP_GOLD = vec3(0.70, 0.60, 0.42);

const float SPELT = 1.0;
const float RYE = 2.0;
const float OATS = 3.0;
const float BARLEY = 4.0;
const float PLOUGHED = 5.0;
const float WEEDS = 6.0;
const float HEMP = 7.0;
const float FLAX = 8.0;
const float CABBAGE = 9.0;

bool is_crop(float kind, float wanted) {
	return abs(kind - wanted) < 0.5;
}

// Height in metres, spring to winter.
vec4 crop_heights(float kind) {
	if (is_crop(kind, SPELT)) return vec4(0.30, 1.15, 0.13, 0.05);
	if (is_crop(kind, RYE)) return vec4(0.42, 1.45, 0.13, 0.05);
	if (is_crop(kind, OATS)) return vec4(0.10, 0.95, 0.11, 0.0);
	if (is_crop(kind, BARLEY)) return vec4(0.13, 0.85, 0.11, 0.0);
	if (is_crop(kind, WEEDS)) return vec4(0.20, 0.34, 0.24, 0.07);
	if (is_crop(kind, HEMP)) return vec4(0.16, 1.75, 0.10, 0.0);
	if (is_crop(kind, FLAX)) return vec4(0.14, 0.72, 0.06, 0.0);
	if (is_crop(kind, CABBAGE)) return vec4(0.14, 0.34, 0.36, 0.0);
	return vec4(0.0);
}

float crop_height(float kind) {
	return dot(crop_heights(kind), season);
}

// How much of the soil the leaves hide.
float crop_cover(float kind) {
	if (is_crop(kind, SPELT) || is_crop(kind, RYE)) return dot(vec4(0.86, 1.0, 0.62, 0.22), season);
	if (is_crop(kind, OATS) || is_crop(kind, BARLEY)) return dot(vec4(0.48, 1.0, 0.60, 0.0), season);
	if (is_crop(kind, WEEDS)) return dot(vec4(0.85, 0.95, 0.90, 0.45), season);
	if (is_crop(kind, PLOUGHED)) return 0.0;
	return dot(vec4(0.45, 0.95, 0.55, 0.0), season);
}

// Colour from above. luck = random number of the strip.
vec3 crop_color(float kind, float luck) {
	vec3 stubble = vec3(0.330, 0.225, 0.082);
	vec3 young = mix(vec3(0.052, 0.150, 0.022), vec3(0.082, 0.180, 0.024), luck);
	vec3 spring = young;
	vec3 summer = vec3(0.52, 0.335, 0.085);
	vec3 autumn = stubble;
	if (is_crop(kind, RYE)) {
		spring = vec3(0.058, 0.142, 0.045);
		summer = vec3(0.500, 0.375, 0.155);
	} else if (is_crop(kind, OATS)) {
		spring = vec3(0.105, 0.200, 0.030);
		summer = mix(vec3(0.520, 0.420, 0.160), vec3(0.330, 0.330, 0.085), luck * 0.6);
	} else if (is_crop(kind, BARLEY)) {
		spring = vec3(0.092, 0.190, 0.038);
		summer = vec3(0.560, 0.400, 0.130);
	} else if (is_crop(kind, WEEDS)) {
		spring = vec3(0.072, 0.118, 0.028);
		summer = vec3(0.128, 0.142, 0.042);
		autumn = vec3(0.140, 0.122, 0.044);
	} else if (is_crop(kind, HEMP)) {
		spring = vec3(0.060, 0.150, 0.024);
		summer = vec3(0.036, 0.105, 0.022);
	} else if (is_crop(kind, FLAX)) {
		spring = vec3(0.080, 0.170, 0.050);
		summer = vec3(0.085, 0.165, 0.105);
	} else if (is_crop(kind, CABBAGE)) {
		spring = vec3(0.075, 0.170, 0.060);
		summer = vec3(0.075, 0.165, 0.085);
		autumn = vec3(0.085, 0.160, 0.085);
	}
	if (kind < 4.5) {
		summer *= mix(vec3(1.0), DEEP_GOLD, painted_look);
	}
	vec3 winter = mix(stubble * 0.55, vec3(0.060, 0.092, 0.030), step(kind, 2.5));
	return (spring * season.x + summer * season.y + autumn * season.z + winter * season.w) * mix(0.86, 1.14, luck);
}
