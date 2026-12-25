// What the leaves of every kind of plant look like through the year. The number
// of the kind comes with each plant (instance custom w, see leaf_trees.gd).
#include "season.gdshaderinc"

const int KIND_COUNT = 20;
// 0 leaves on houses, 1 beech, 2 maple, 3 alder, 4 willow, 5 cherry, 6 pear,
// 7 apple, 8 birch, 9 hazel, 10 bramble, 11 bilberry, 12 bare dead twigs,
// 13 to 15 mean dead wood in foliage.gdshader, 16 oak, 17 ash, 18 lime, 19 larch.
const vec3 SPRING_LEAF[KIND_COUNT] = {
	vec3(0.075, 0.180, 0.030), vec3(0.076, 0.200, 0.026), vec3(0.104, 0.188, 0.026), vec3(0.048, 0.142, 0.034), vec3(0.122, 0.196, 0.062),
	vec3(0.100, 0.176, 0.032), vec3(0.088, 0.178, 0.034), vec3(0.086, 0.180, 0.044), vec3(0.096, 0.205, 0.034), vec3(0.108, 0.210, 0.030),
	vec3(0.045, 0.125, 0.026), vec3(0.050, 0.150, 0.026), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.118, 0.178, 0.030), vec3(0.090, 0.172, 0.036), vec3(0.094, 0.208, 0.034), vec3(0.150, 0.250, 0.062) };
const vec3 SUMMER_LEAF[KIND_COUNT] = {
	vec3(0.052, 0.135, 0.022), vec3(0.044, 0.135, 0.020), vec3(0.060, 0.135, 0.020), vec3(0.034, 0.105, 0.028), vec3(0.092, 0.150, 0.058),
	vec3(0.050, 0.130, 0.020), vec3(0.054, 0.140, 0.024), vec3(0.062, 0.140, 0.034), vec3(0.070, 0.155, 0.026), vec3(0.068, 0.155, 0.022),
	vec3(0.036, 0.105, 0.022), vec3(0.036, 0.115, 0.024), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.044, 0.112, 0.020), vec3(0.054, 0.128, 0.032), vec3(0.054, 0.142, 0.022), vec3(0.095, 0.180, 0.050) };
// Every tree and every leaf lies somewhere between two autumn colours.
const vec3 AUTUMN_FIRST[KIND_COUNT] = {
	vec3(0.340, 0.200, 0.018), vec3(0.370, 0.250, 0.024), vec3(0.500, 0.370, 0.020), vec3(0.095, 0.120, 0.024), vec3(0.330, 0.300, 0.050),
	vec3(0.480, 0.190, 0.016), vec3(0.330, 0.200, 0.022), vec3(0.260, 0.235, 0.034), vec3(0.520, 0.390, 0.026), vec3(0.440, 0.330, 0.026),
	vec3(0.130, 0.100, 0.022), vec3(0.260, 0.060, 0.018), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.290, 0.170, 0.030), vec3(0.230, 0.220, 0.036), vec3(0.460, 0.350, 0.026), vec3(0.470, 0.340, 0.032) };
const vec3 AUTUMN_LAST[KIND_COUNT] = {
	vec3(0.350, 0.045, 0.018), vec3(0.255, 0.084, 0.020), vec3(0.430, 0.072, 0.016), vec3(0.120, 0.085, 0.024), vec3(0.420, 0.330, 0.040),
	vec3(0.430, 0.045, 0.014), vec3(0.340, 0.070, 0.016), vec3(0.360, 0.220, 0.022), vec3(0.480, 0.300, 0.018), vec3(0.380, 0.190, 0.018),
	vec3(0.260, 0.048, 0.022), vec3(0.330, 0.036, 0.016), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.215, 0.092, 0.026), vec3(0.330, 0.270, 0.034), vec3(0.390, 0.230, 0.020), vec3(0.440, 0.275, 0.024) };
// Beeches and hazels keep some dry leaves, brambles stay half green.
const vec3 OLD_LEAF = vec3(0.260, 0.125, 0.050);
const float WINTER_SHARE[KIND_COUNT] = { 0.10, 0.10, 0.0, 0.0, 0.0, 0.0, 0.0, 0.02, 0.0, 0.03, 0.45, 0.15, 0.0, 0.0, 0.0, 0.0, 0.22, 0.0, 0.0, 0.0 };
const float AUTUMN_SHARE[KIND_COUNT] = { 0.85, 0.92, 0.84, 0.80, 0.86, 0.80, 0.86, 0.88, 0.82, 0.80, 0.95, 0.85, 0.0, 0.0, 0.0, 0.0, 0.93, 0.70, 0.84, 1.0 };

// How many of its leaves the plant carries, 0-1.
float leaf_share(int kind, float luck) {
	float autumn = clamp(AUTUMN_SHARE[kind] + (luck - 0.5) * 0.30, 0.0, 1.0);
	float full = kind == 12 ? 0.0 : 1.0;
	return full * (season.x + season.y) + autumn * season.z + WINTER_SHARE[kind] * step(0.45, luck) * season.w;
}

// The same for painted crowns, whose sunny side is painted lighter than this:
// beech golden orange to copper, birch lemon, maple red, oak russet.
const vec3 PAINTED_FIRST[KIND_COUNT] = {
	vec3(0.340, 0.200, 0.018), vec3(0.480, 0.215, 0.014), vec3(0.500, 0.155, 0.014), vec3(0.170, 0.200, 0.030), vec3(0.370, 0.330, 0.045),
	vec3(0.500, 0.150, 0.016), vec3(0.420, 0.245, 0.020), vec3(0.330, 0.290, 0.034), vec3(0.560, 0.440, 0.020), vec3(0.440, 0.350, 0.026),
	vec3(0.180, 0.110, 0.022), vec3(0.300, 0.060, 0.018), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.370, 0.180, 0.026), vec3(0.340, 0.320, 0.040), vec3(0.500, 0.380, 0.022), vec3(0.500, 0.340, 0.028) };
const vec3 PAINTED_LAST[KIND_COUNT] = {
	vec3(0.350, 0.045, 0.018), vec3(0.370, 0.100, 0.016), vec3(0.460, 0.040, 0.014), vec3(0.210, 0.160, 0.028), vec3(0.430, 0.330, 0.036),
	vec3(0.420, 0.038, 0.014), vec3(0.400, 0.085, 0.016), vec3(0.420, 0.240, 0.022), vec3(0.540, 0.350, 0.016), vec3(0.420, 0.210, 0.018),
	vec3(0.260, 0.048, 0.022), vec3(0.330, 0.036, 0.016), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.270, 0.095, 0.024), vec3(0.420, 0.300, 0.030), vec3(0.460, 0.260, 0.018), vec3(0.470, 0.260, 0.020) };
// Only a few oaks and beeches keep dry leaves, all others are quite bare.
const float PAINTED_WINTER_OAK = 0.14;
const float PAINTED_WINTER_BEECH = 0.08;

float painted_leaf_share(int kind, float luck) {
	float winter = kind == 16 ? PAINTED_WINTER_OAK : (kind == 1 ? PAINTED_WINTER_BEECH * step(0.6, luck) : 0.0);
	return (kind == 12 ? 0.0 : 1.0) * (season.x + season.y + season.z) + winter * season.w;
}

vec3 painted_autumn(int kind, float turned) {
	return mix(SUMMER_LEAF[kind] * vec3(2.3, 1.9, 1.2), mix(PAINTED_FIRST[kind], PAINTED_LAST[kind], turned), smoothstep(0.04, 0.24, turned));
}

// turned: 0 = just beginning to change colour, 1 = far on.
vec3 leaf_color(int kind, float turned) {
	vec3 autumn = mix(AUTUMN_FIRST[kind], AUTUMN_LAST[kind], turned);
	// A few leaves are late and still green.
	autumn = mix(SUMMER_LEAF[kind] * 1.5, autumn, smoothstep(0.02, 0.20, turned));
	return SPRING_LEAF[kind] * season.x + SUMMER_LEAF[kind] * season.y + autumn * season.z + OLD_LEAF * season.w;
}

// Herbs carry their own green; the year fades it. rust = how brown it gets.
vec3 herb_color(vec3 green, float rust) {
	float light = dot(green, vec3(0.25, 0.65, 0.10));
	vec3 summer = green * vec3(1.35, 0.98, 0.72);
	vec3 autumn = mix(light * vec3(1.55, 1.05, 0.22), light * vec3(2.35, 1.00, 0.26), rust);
	vec3 winter = light * mix(vec3(1.25, 1.10, 0.55), vec3(1.9, 1.05, 0.50), rust);
	return green * season.x + summer * season.y + mix(green, autumn, 0.75) * season.z + mix(green, winter, 0.7) * season.w;
}
