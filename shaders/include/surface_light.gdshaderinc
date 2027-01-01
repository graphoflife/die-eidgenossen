// light() for all our surfaces. Needs: varying vec3 lit_pos (world position).
// With #define FINE_SURFACE before the include, fragment() also sets fine_normal
// (view space) and fine_rough. Only the sunlight sees them. NORMAL and ROUGHNESS
// are then the simple shape: the engine draws everything twice, first only depth
// and normal, and that first time no pattern is looked up for them.
#include "sun_light.gdshaderinc"

// With #define ROOFED_SURFACE fragment() also sets open_air: 0 in a closed room, where
// neither meadow nor sky lights the shade.
#ifdef ROOFED_SURFACE
varying float open_air;
const float ROOM_FILL = 0.10;
#endif

#ifdef FINE_SURFACE
varying vec3 fine_normal;
varying float fine_rough;
#endif

// With #define STONE_SURFACE fragment() also sets stone_here: how much of it is bare rock, 0-1. A wall that
// looks away from the sun gets light from all the bright rock around it, so its shape stays readable.
#ifdef STONE_SURFACE
varying float stone_here;
const vec3 STONE_SHADE_FILL = vec3(0.150, 0.146, 0.138);
#define SNOWY_SURFACE
#endif

// With #define SNOWY_SURFACE, for all that snow lies on:
#ifdef SNOWY_SURFACE
// Snow in the shade of a mountain: blue from the sky, lighter where it faces the bright side. With the green light of
// woods and meadows it was flat and grey.
const vec3 SNOW_SHADE_FILL = vec3(0.098, 0.140, 0.196);
const vec2 SNOW_FROM = vec2(0.33, 0.47);  // ALBEDO.g: only snow is so bright on them
#endif

// Sunlight thrown back by meadow and soil, and the blue of the open sky.
const vec3 GROUND_BOUNCE = vec3(0.155, 0.112, 0.058);
const vec3 SKY_FILL = vec3(0.020, 0.036, 0.082);
// Light that finds its way under trees and eaves and behind mountains by day: green-blue from
// above, warm from below. Keeps colours readable in the shade.
const vec3 SHADE_FILL_ABOVE = vec3(0.092, 0.135, 0.122);
const vec3 SHADE_FILL_BELOW = vec3(0.115, 0.098, 0.066);

// With #define WATER_SURFACE fragment() also sets water_here: how much of it is water, 0-1. That part is lit
// as in water.gdshader, by water_look.gdshaderinc; it adds to SPECULAR_LIGHT, for ALBEDO belongs to the land.
#ifdef WATER_SURFACE
varying float water_here;
varying float water_width;   // of the sun's path
varying float water_even;
varying float water_sparks;
varying vec3 water_scatters; // what the body throws back in full light
varying vec3 water_mirrors;  // mountains in the mirror, lit by the sun
#endif

void light() {
#ifdef FINE_SURFACE
	vec3 facet = normalize(fine_normal);
	float rough_here = fine_rough;
#else
	vec3 facet = NORMAL;
	float rough_here = ROUGHNESS;
#endif
	float unblocked = LIGHT_IS_DIRECTIONAL ? light_reaches(lit_pos) : 1.0;
	vec3 incoming = LIGHT_COLOR * ATTENUATION * unblocked;
	float facing = clamp(dot(facet, LIGHT), 0.0, 1.0);
	// A little like paint: the lit side stays full almost up to its edge.
	float painted = mix(facing, smoothstep(0.0, 0.62, facing), 0.45);
	DIFFUSE_LIGHT += incoming * painted / PI;
	DIFFUSE_LIGHT += incoming * BACKLIGHT * (1.0 - facing) / PI;
	// Looking against the light, leaves and grass glow and edges shine.
	float against = clamp(-dot(VIEW, LIGHT), 0.0, 1.0);
	against *= against * against;
	DIFFUSE_LIGHT += incoming * BACKLIGHT * against * 1.6 / PI;
	float rim = 1.0 - clamp(dot(facet, VIEW), 0.0, 1.0);
	DIFFUSE_LIGHT += incoming * against * rim * rim * rim * 0.45 / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float open_share = 1.0;
#ifdef ROOFED_SURFACE
		open_share = mix(ROOM_FILL, 1.0, open_air);
#endif
		// Shaded sides: warm light from the sunny ground below, blue from above.
		float up = dot(facet, VIEW_MATRIX[1].xyz) * 0.5 + 0.5;
		float high = clamp(dot(LIGHT, VIEW_MATRIX[1].xyz) * 1.6, 0.0, 1.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * open_share * unblocked * (GROUND_BOUNCE * (1.0 - up) * high + SKY_FILL * up) / PI;
		// Moonlight is too weak for this, so nights stay dark.
		float daylight = clamp(LIGHT_COLOR.r / PI - 0.5, 0.0, 1.0);
		vec3 shade_fill = mix(SHADE_FILL_BELOW, SHADE_FILL_ABOVE, up);
#ifdef SNOWY_SURFACE
		float snowy_here = smoothstep(SNOW_FROM.x, SNOW_FROM.y, ALBEDO.g);
		shade_fill = mix(shade_fill, SNOW_SHADE_FILL * mix(0.45, 1.30, smoothstep(-0.35, 0.85, dot(facet, LIGHT))), snowy_here);
#endif
		DIFFUSE_LIGHT += LIGHT_COLOR * open_share * (1.0 - ATTENUATION * unblocked) * daylight * shade_fill / PI;
#ifdef STONE_SURFACE
		DIFFUSE_LIGHT += LIGHT_COLOR * daylight * stone_here * (1.0 - snowy_here) * (1.0 - painted * ATTENUATION * unblocked) * STONE_SHADE_FILL * (0.75 + 0.5 * up) / PI;
#endif
	}
	vec3 halfway = normalize(VIEW + LIGHT);
	float a = max(rough_here * rough_here, 0.003);
	float nh = clamp(dot(facet, halfway), 0.0, 1.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float fresnel = 0.04 + 0.96 * pow(1.0 - clamp(dot(LIGHT, halfway), 0.0, 1.0), 5.0);
	float dry = 1.0;
#ifdef WATER_SURFACE
	dry -= water_here;
	if (water_here > 0.0) {
		float height = clamp(dot(VIEW_MATRIX[1].xyz, LIGHT), 0.0, 1.0);
		vec3 seen = water_scatters * sqrt(height) * 0.52 + water_mirrors;
		vec3 shine = shine_color(incoming, height, water_even) * SPECULAR_AMOUNT * water_shine(facet, VIEW, LIGHT, water_width, water_even, water_sparks);
		SPECULAR_LIGHT += (incoming * seen + shine) / PI * water_here;
	}
#endif
	SPECULAR_LIGHT += dry * incoming * facing * SPECULAR_AMOUNT * fresnel * min(a * a / (PI * d * d), 60.0) * 0.25;
}
