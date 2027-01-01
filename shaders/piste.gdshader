shader_type spatial;
// Groomed snow over the land: cords of the machine, bare ice, soft lumps, ruts
// and lines of blue dye. COLOR: r ice, g soft, b ruts, a = how much of it there is.
// UV in metres: x across, y down the piste. UV2.x = 1: blue dye.
render_mode depth_draw_never, cull_disabled;
#include "include/snow.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 lit_pos;
varying float dye;
varying float away;
#define FINE_SURFACE
#define SNOWY_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dye = UV2.x;
	// A little towards the viewer, more from afar: never at odds with the ground.
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	away = length(seen);
	seen *= 1.0 - (0.010 + 0.0032 * max(away - 9.0, 0.0) + UV2.x * (0.006 + 0.0012 * away)) / max(away, 0.1);
	// Far off the ground is drawn with a coarse net that would cut through the piste.
	seen += (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * clamp((away - 110.0) * 0.0022, 0.0, 1.2);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	float snow = smoothstep(0.15, 0.40, fresh_snow(lit_pos.y));
	float soft_noise = texture(noise_tex, UV * 0.021).r;
	float grain = texture(noise_tex, UV * 0.37).r;
	float lumps = texture(noise_tex, UV * vec2(0.16, 0.10)).r;
	float ice = COLOR.r;
	float soft = COLOR.g;
	float ruts = COLOR.b;

	// The machine leaves cords a hand apart in lanes of five metres.
	float near = smoothstep(26.0, 6.0, away);
	float cords = clamp(1.0 - ice * 1.3 - soft - ruts * 0.9, 0.0, 1.0);
	float cord = sin(UV.x * 48.0 + (soft_noise - 0.5) * 3.0);
	float lane = smoothstep(0.03, 0.0, abs(fract(UV.x / 5.0 + 0.5) - 0.5) - 0.475) ;
	vec3 color = SNOW_COLOR * mix(0.985, 1.05, soft_noise);
	color *= 1.0 - 0.055 * cords * near * (0.5 - 0.5 * cord);
	color *= mix(1.0, 0.965, step(0.5, fract(UV.x / 10.0)) * cords);
	color *= mix(0.95, 1.0, lane);

	// Scraped ice: grey-blue, with streaks down the hill.
	float streak = texture(noise_tex, UV * vec2(0.42, 0.030)).r;
	float glassy = smoothstep(0.36, 0.60, ice * 0.62 + streak * 0.42);
	color = mix(color, vec3(0.330, 0.455, 0.570) * mix(0.82, 1.16, streak), glassy * 0.82);
	// Pushed together and soft.
	color *= 1.0 - soft * 0.16 * smoothstep(0.62, 0.36, lumps);
	// Grooves of those who went before.
	float bend = (soft_noise - 0.5) * 7.0;
	float groove = smoothstep(0.35, 0.95, sin(UV.x * 2.6 + bend + sin(UV.y * 0.07) * 3.0));
	color = mix(color, vec3(0.45, 0.545, 0.66), ruts * groove * 0.62);
	color = mix(color, vec3(0.030, 0.155, 0.42), dye * (0.74 + 0.25 * grain));

	vec3 bump = vec3(0.0);
	bump.x += cords * near * cos(UV.x * 48.0 + (soft_noise - 0.5) * 3.0) * 0.20;
	bump.x += ruts * cos(UV.x * 2.6 + bend + sin(UV.y * 0.07) * 3.0) * 0.34;
	bump.xz += (vec2(texture(noise_tex, (UV + vec2(0.4, 0.0)) * vec2(0.16, 0.10)).r, texture(noise_tex, (UV + vec2(0.0, 0.4)) * vec2(0.16, 0.10)).r) - lumps) * -(soft * 3.4 + 0.5 + ruts);
	fine_normal = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	fine_rough = mix(mix(0.78, 0.95, soft), 0.26, glassy);
	ALBEDO = color;
	ROUGHNESS = fine_rough;
	SPECULAR = mix(0.15, 0.5, glassy);
	ALPHA = COLOR.a * snow * mix(1.0, 0.85, dye);
}
