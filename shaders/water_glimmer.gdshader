shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, specular_disabled, ambient_light_disabled;
// Light under a roof over water: the waves throw it up against boards and
// beams, and through gaps between the shingles small spots of sun fall on the
// planks. Drawn over the finished surface. COLOR.r = 0 below the roof, 1 on the
// planks; COLOR.g = metres from there up to the roof / 5; COLOR.b = 1 where it fades out.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float glimmer = 0.055;
uniform float warm = 0.010;    // even light from below
uniform float spots = 0.32;
uniform float reach = 45.0;    // metres from the eye, then it is gone
global uniform vec3 sun_dir;
global uniform float wetness;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = 1.0 - smoothstep(reach * 0.5, reach, length(VERTEX));
	float shown;
	if (COLOR.r < 0.5) {
		// Two nets of waves that slide over each other.
		vec2 at = place.xz * 0.115;
		float a = texture(noise_tex, at + vec2(TIME * 0.011, TIME * 0.007)).r;
		float b = texture(noise_tex, at.yx * 1.23 + vec2(-TIME * 0.009, TIME * 0.012)).r;
		float net = 1.0 - smoothstep(0.0, 0.055, abs(a - b));
		shown = (warm + glimmer * net * net) * (1.0 - COLOR.b);
	} else {
		// Where the ray of sun came through the roof: the spots wander with the day.
		vec2 roof = place.xz + sun_dir.xz / max(sun_dir.y, 0.15) * COLOR.g * 5.0;
		vec2 cell = floor(roof * 1.7);
		vec2 luck = fract(sin(vec2(dot(cell, vec2(12.9, 78.2)), dot(cell, vec2(39.3, 11.1)))) * 4375.5);
		vec2 off = fract(roof * 1.7) - 0.25 - 0.5 * luck;
		float size = 0.05 + 0.11 * luck.x;
		shown = spots * step(0.80, luck.y) * (1.0 - smoothstep(size * 0.55, size, length(off * vec2(1.0, 0.7)))) * smoothstep(0.12, 0.35, sun_dir.y);
	}
	ALBEDO = vec3(shown * away * (1.0 - 0.7 * wetness));
}

void light() {
	// The roof is in the shade: what counts is only how strong the sun is outside.
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * vec3(1.0, 0.88, 0.70) / PI;
	}
}
