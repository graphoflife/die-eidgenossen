shader_type spatial;
// Sunlight in the air of a room, with dust drifting through it. The mesh is a few
// sheets in a window; here they are drawn out along the light down to the floor.
// UV.x = across the sheet, UV.y = 0 at the window, 1 on the floor.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 beam = vec3(0.0, -1.0, 0.0);   // the way of the light, in the room
uniform float strength = 0.0;
uniform vec3 tone : source_color = vec3(1.0, 0.86, 0.62);
const float LONGEST = 6.0;

varying vec3 at;

void vertex() {
	VERTEX += beam * min(VERTEX.y / max(-beam.y, 0.05), LONGEST) * UV.y;
	at = VERTEX;
}

void fragment() {
	float soft = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	soft *= (1.0 - 0.75 * UV.y) * smoothstep(0.15, 1.0, -VERTEX.z);
	// One grain of dust in some of the small cubes of air.
	vec3 air = at * 11.0 + vec3(0.20 * sin(TIME * 0.21), -TIME * 0.10, TIME * 0.07);
	vec3 cell = floor(air);
	vec3 luck = fract(sin(vec3(dot(cell, vec3(12.99, 78.23, 37.72)), dot(cell, vec3(39.35, 11.14, 83.16)), dot(cell, vec3(73.16, 52.24, 9.15)))) * 43758.5);
	float grain = smoothstep(0.11, 0.03, length(fract(air) - 0.25 - luck * 0.5)) * step(0.72, luck.x) * (0.5 + 0.5 * sin(TIME * (0.6 + luck.y) + luck.z * 6.3));
	ALBEDO = tone * strength * soft * (0.045 + 0.55 * grain);
}
