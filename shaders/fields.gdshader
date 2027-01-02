shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Ploughed strips: a low ridge of soil that carries its crop. From afar the
// surface rises to the height of the crop, close by crops.gdshader draws stalks.
// UV = metres along and across the strip, UV2 = crop, random number of the strip.
// Vertex colour: r = 0 at the lifted that dips into the ground, else 1.
#include "include/crops.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/patterns.gdshaderinc"
#include "include/wind.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Between these distances the stalks give way to the raised surface.
uniform vec2 stalks_end = vec2(22.0, 40.0);
// 1 = the ridges go down into the ground under closed snow.
uniform float sinks_in_snow = 0.0;
global uniform float wetness;
varying vec3 lit_pos;
varying float raised;
varying float lifted;
#define SNOWY_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	raised = smoothstep(stalks_end.x, stalks_end.y, distance(world, CAMERA_POSITION_WORLD));
	lifted = COLOR.r;
	VERTEX.y += crop_height(UV2.x) * 0.86 * raised * step(0.5, COLOR.r) * (0.90 + 0.2 * textureLod(noise_tex, world.xz * 0.05, 0.0).r);
	VERTEX.y -= sinks_in_snow * 0.5 * smoothstep(0.75, 0.98, fresh_snow(world.y));
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(35.0, 90.0, away);
	float kind = floor(UV2.x + 0.5);
	float luck = UV2.y;
	float broad = texture(noise_tex, lit_pos.xz * 0.021).r;
	float cloud = texture(noise_tex, lit_pos.xz * 0.13 + luck).r;
	vec4 clods = pattern(UV * vec2(0.30, 0.42) + luck * 7.0, SOIL);
	// The plough lays one slice of earth beside the other.
	float furrow = UV.y * 3.3 + (cloud - 0.5) * 0.9;
	float slice = sin(furrow * TAU);
	float fresh = is_crop(kind, PLOUGHED) ? 1.0 : (is_crop(kind, WEEDS) ? 0.0 : 0.45);
	fresh = mix(fresh, 0.75, season.z * step(kind, 4.5) * step(0.5, luck));
	vec3 soil = mix(vec3(0.078, 0.048, 0.028), vec3(0.235, 0.155, 0.090), clods.y * 0.9 + 0.12 * slice * fresh * near);
	soil *= 0.80 + 0.45 * broad;
	float cover = crop_cover(kind);
	// Autumn: every second strip of stubble is already under the plough.
	cover *= 1.0 - season.z * step(kind, 4.5) * step(0.5, luck);
	// Gaps where seed was washed out or birds came; rows show through low crops.
	float thin = smoothstep(0.0, 0.35, cover * 1.35 - (1.0 - clods.x) * 0.55 * near - smoothstep(0.55, 0.85, cloud) * 0.35 * (1.0 - season.y));
	vec3 leaves = crop_color(kind, luck) * (0.72 + 0.56 * cloud);
	vec4 turf = pattern(UV * 0.42 + luck * 3.0, GRASS);
	leaves *= mix(1.0, 0.34 + 1.55 * turf.y, max(near, 0.35));
	// Wind draws waves over standing grain.
	float gust = gust_at(lit_pos.xz, noise_tex);
	leaves *= 1.0 + 0.30 * (gust - 0.35) * season.y * smoothstep(0.5, 1.0, crop_height(kind)) * clamp(length(wind_vector) * 0.25, 0.0, 1.0);
	float bald = mix(thin, thin * 0.62, near * (1.0 - raised) * step(0.2, crop_height(kind)));
	vec3 color = mix(soil, leaves, bald);
	// The flank of the standing crop lies in its own shade.
	color *= mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 1.0, lifted), raised * step(0.3, crop_height(kind)));
	color *= mix(0.72, 1.0, smoothstep(0.02, 0.5, lifted));
	color *= mix(1.0, 0.60, wetness);
	float white = smoothstep(clods.x * 0.55, clods.x * 0.55 + 0.3, fresh_snow(lit_pos.y) * 1.12);
	ALBEDO = mix(color, SNOW_COLOR, white);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	SPECULAR = 0.2;
	BACKLIGHT = leaves * bald * 0.5 * season.y;
	vec3 along = normalize(dFdx(lit_pos) * dFdy(UV.y) - dFdy(lit_pos) * dFdx(UV.y) + 1e-6);
	vec3 bump = (VIEW_MATRIX * vec4(clods.z * 0.6, 0.0, clods.w * 0.6, 0.0)).xyz * (1.0 - bald) * near;
	vec3 across = normalize(cross((VIEW_MATRIX * vec4(along, 0.0)).xyz, NORMAL) + 1e-5);
	NORMAL = normalize(NORMAL + (bump + across * cos(furrow * TAU) * 0.35 * fresh * near * (1.0 - bald)) * (1.0 - white));
}
