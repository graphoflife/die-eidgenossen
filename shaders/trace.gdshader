shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// What animals leave behind: heaps, nests, bones, feathers, stalks.
// Instance custom: x = brightness, y = random, z = 1: feather with bars, w = seen up to, metres.
// Colour: of the vertex times that of the instance.
#include "include/snow.gdshaderinc"
#include "include/ground_color.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
/** Grain per metre, and how rough it is. */
uniform float grain = 9.0;
uniform float relief = 0.004;
/** Under this share of a snow cover it has disappeared; above 1 = never. */
uniform float buried = 0.45;
uniform float barbs = 0.0;
uniform float gloss = 0.0;
uniform float thin = 0.0;
global uniform float wetness;

varying vec3 lit_pos;
varying vec3 rest;
varying vec3 rest_normal;
varying float luck;
varying float barred;
#define SNOWY_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float reach = INSTANCE_CUSTOM.w;
	float away = distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	// It shrinks away softly instead of popping up.
	float size = 1.0 - smoothstep(reach * 0.78, reach, away);
	size *= 1.0 - smoothstep(buried * 0.6, buried, fresh_snow(root.y));
	rest = VERTEX;
	rest_normal = NORMAL;
	VERTEX *= size;
	luck = INSTANCE_CUSTOM.y;
	barred = INSTANCE_CUSTOM.z;
	COLOR.rgb *= INSTANCE_CUSTOM.x;
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 p = rest * grain + luck * 7.0;
	// Seen from three sides, so that steep parts have no streaks.
	vec3 sides = pow(abs(rest_normal), vec3(3.0));
	sides /= sides.x + sides.y + sides.z + 0.001;
	float coarse = texture(noise_tex, p.zy).r * sides.x + texture(noise_tex, p.xz).r * sides.y + texture(noise_tex, p.xy).r * sides.z;
	float fine = texture(noise_tex, p.zy * 3.7).r * sides.x + texture(noise_tex, p.xz * 3.7).r * sides.y + texture(noise_tex, p.xy * 3.7).r * sides.z;
	float bump = coarse * 0.6 + fine * 0.4;
	vec3 color = COLOR.rgb * mix(1.0, 0.45 + 1.1 * bump, clamp(relief * 180.0, 0.0, 1.0));
	if (barbs > 0.5) {
		// Barbs run outwards and forwards from the shaft, some stick together.
		float aside = abs(UV.x - 0.5) * 2.0;
		float line = (UV.y * 58.0 - aside * 5.0);
		float width = fwidth(line);
		color *= mix(0.80 + 0.35 * abs(fract(line) - 0.5) * 2.0, 0.97, smoothstep(0.3, 1.0, width));
		color *= 0.86 + 0.28 * texture(noise_tex, vec2(floor(line) * 0.13, luck)).r;
		float bars = smoothstep(0.35, 0.65, abs(fract(UV.y * 11.0) - 0.5) * 2.0);
		color = mix(color, mix(vec3(0.012, 0.016, 0.030), color, bars), barred * step(UV.x, 0.48));
		color = mix(color, vec3(0.012), barred * step(0.52, UV.x) * 0.92);
		color = mix(color, vec3(0.55, 0.54, 0.50), (1.0 - smoothstep(0.10, 0.24, UV.y)) * 0.8);
	}
	if (relief > 0.0) {
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 rx = cross(py, n);
		vec3 ry = cross(n, px);
		float det = dot(px, rx);
		vec3 slope = sign(det) * (dFdx(bump) * rx + dFdy(bump) * ry) * relief;
		// Further away the grain is smaller than a pixel and would sparkle.
		n = normalize(abs(det) * n - slope * (1.0 - smoothstep(4.0, 14.0, length(VERTEX))));
	}
	color *= mix(1.0, 0.62, wetness);
	float up = dot(n, VIEW_MATRIX[1].xyz);
	float white = smoothstep(bump * 0.7, bump * 0.7 + 0.25, fresh_snow(lit_pos.y) * smoothstep(0.15, 0.7, up) * 1.15);
	if (COLOR.a < 0.5) {
		white = max(white, old_snow(lit_pos.xz, lit_pos.y, noise_tex) * smoothstep(0.45, 0.75, up));
	}
	ALBEDO = mix(color, SNOW_COLOR, white);
	BACKLIGHT = ALBEDO * thin;
	ROUGHNESS = mix(mix(0.95, 0.5, gloss), 0.42, wetness * 0.7 * (1.0 - white));
	SPECULAR = 0.12 + gloss * 0.35;
	NORMAL = n;
}
