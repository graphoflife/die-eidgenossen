shader_type spatial;
// Lit windows of far towns at night: small warm points that always face the eye.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float lit = 0.0;              // 0-1, from town_lights.gd
uniform float size_metres = 7.0;
uniform float least_pixels = 3.2;     // never smaller, or the points would flicker
uniform float strength = 1.5;
uniform float round_earth = 0.0;      // 1 = the points sink with distance from the eye
varying float faint;
const float DROP = 0.87 / (2.0 * 6371000.0);  // as in far_land.gdshader

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	middle.y -= dot(middle.xz - CAMERA_POSITION_WORLD.xz, middle.xz - CAMERA_POSITION_WORLD.xz) * DROP * round_earth;
	float away = distance(middle, CAMERA_POSITION_WORLD);
	float pixel = 2.0 * away / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wide = max(size_metres, pixel * least_pixels);
	// A point drawn too large gives the same light, only spread out.
	faint = clamp(size_metres / (pixel * least_pixels), 0.25, 1.0) * step(INSTANCE_CUSTOM.x, lit);
	wide *= step(INSTANCE_CUSTOM.x, lit) * step(0.001, lit);
	vec4 seen = VIEW_MATRIX * vec4(middle, 1.0);
	seen.xy += VERTEX.xy * wide;
	seen.z += 6.0;  // in front of the wall
	POSITION = PROJECTION_MATRIX * seen;
	VERTEX = seen.xyz;
}

void fragment() {
	float round = 1.0 - smoothstep(0.2, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = COLOR.rgb * strength * faint * round;
}
