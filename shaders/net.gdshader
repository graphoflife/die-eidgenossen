shader_type spatial;
// A safety net: meshes of cord. UV in metres. Far away a thin veil.
render_mode cull_disabled, depth_draw_opaque;
#include "include/sun_light.gdshaderinc"

uniform vec3 cord = vec3(0.62, 0.075, 0.020);
varying float away;

void vertex() {
	away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 cell = abs(fract(UV / 0.11) - 0.5);
	float width = 0.055;
	float line = smoothstep(0.5 - width * 1.6, 0.5 - width, max(cell.x, cell.y));
	float band = step(UV.y, 0.05) + step(1.72, UV.y);
	float share = clamp(max(mix(line, 0.30, smoothstep(6.0, 26.0, away)), band), 0.0, 1.0);
	ALBEDO = cord;
	ROUGHNESS = 0.9;
	BACKLIGHT = cord * 0.5;
	ALPHA = share * smoothstep(420.0, 300.0, away);
}
