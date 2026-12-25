shader_type spatial;
// Sunlight or moonlight through a crack in the roof of a hall, see crack_rock.gdshader. UV.x = along the
// crack, UV.y = 0 at the crack, 1 at the bottom. Drawn after the darkness of the cave and the picture under water.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float strength = 1.0;
uniform vec3 tone : source_color = vec3(1.0, 0.90, 0.68);
uniform vec3 wet_tone : source_color = vec3(0.45, 0.92, 0.95);
uniform float water_level = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float beam = 0.34;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Brightest in its heart, fading out to both sides.
	float soft = pow(max(sin(PI * clamp(UV.x, 0.0, 1.0)), 0.0), 2.2) * 1.35;
	// Several shafts side by side that come and go slowly.
	float shafts = 0.60 + 0.22 * sin(UV.x * 23.0 + TIME * 0.23) + 0.18 * sin(UV.x * 41.0 - TIME * 0.31 + 2.0);
	float wet = smoothstep(0.05, -0.15, at.y - water_level);
	// Waves bend the light: under water it flickers.
	shafts = mix(shafts, 0.5 + 0.5 * sin(UV.x * 31.0 + 1.3 * sin(TIME * 0.9 + at.y * 0.8) + TIME * 0.7), wet * 0.6);
	float eye_wet = step(CAMERA_POSITION_WORLD.y, water_level);
	float seen = mix(1.0, 0.22, abs(eye_wet - wet));
	// Seen from the air it melts into the water instead of being cut off by it.
	seen *= mix(mix(0.25, 1.0, smoothstep(0.0, 1.1, at.y - water_level)), 1.0, max(eye_wet, wet));
	float away = distance(at, CAMERA_POSITION_WORLD);
	seen *= smoothstep(0.4, 2.5, away) * mix(1.0, smoothstep(22.0, 6.0, away), wet);
	// No line where a sheet stands edgeways, no hard end where it meets the rock.
	vec3 across = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	seen *= smoothstep(0.03, 0.35, abs(dot(across, normalize(VERTEX))));
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(textureLod(depth_tex, SCREEN_UV, 0.0).r, 0.0000001), 1.0);
	seen *= smoothstep(0.0, 1.2, VERTEX.z - behind.z / behind.w);
	ALBEDO = mix(tone, wet_tone, wet) * strength * beam * soft * shafts * seen * (1.0 - 0.8 * UV.y);
}
