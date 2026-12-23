shader_type spatial;
// Takes no shadows: a thin curved cloth only gets stripes from its own.
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;
// A square sail of coarse linen hanging from its yard, or a long pennant.
// UV: x across, y from the yard down. The mesh is flat, one metre in size.
uniform vec2 size = vec2(4.4, 4.0);
uniform float fill = 0.0;        // -1 to 1: pressed against the mast ... full of wind
uniform float flap = 0.0;        // 0-1 without wind in it
uniform float seconds = 0.0;
uniform vec3 color : source_color = vec3(0.78, 0.70, 0.55);
uniform vec3 stripe : source_color = vec3(0.78, 0.70, 0.55);
uniform bool pennant = false;
uniform sampler2D grain_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;

vec3 shape(vec2 uv) {
	if (pennant) {
		float far = uv.x;
		float wave = sin(far * 9.0 - seconds * 7.5) * 0.10 * far + sin(far * 17.0 - seconds * 11.0) * 0.03 * far;
		return vec3(far * size.x, (0.5 - uv.y) * size.y * (1.0 - 0.75 * far) - far * far * size.x * mix(0.75, 0.05, fill), wave * size.x * 0.6);
	}
	float x = uv.x * 2.0 - 1.0;
	float open = clamp(size.y / 1.5, 0.0, 1.0);
	// Held at the yard and at both lower corners.
	float belly = (1.0 - x * x * 0.88) * sin(min(uv.y * 0.72 + 0.03, 1.0) * PI * 0.88);
	float deep = belly * size.x * 0.27 * fill * open;
	float shake = (sin(uv.y * 7.0 - seconds * 9.0 + x * 3.0) * 0.6 + sin(uv.y * 11.0 - seconds * 14.0 - x * 5.0) * 0.4) * uv.y;
	deep += shake * flap * 0.16 * open;
	float narrow = 1.0 - 0.05 * uv.y - 0.05 * abs(fill) * sin(uv.y * PI);
	// The foot is cut in a bow, and creeps up when the sail is full.
	float down = uv.y * size.y * (1.0 - 0.06 * abs(fill)) - (1.0 - x * x) * 0.20 * uv.y * open;
	// Rolled up it is a thick bundle on the yard.
	float roll = (1.0 - open);
	vec3 bundle = vec3(x * size.x * 0.5, 0.02 - 0.13 * sin(uv.y * TAU) * (0.8 + 0.2 * cos(x * 21.0)), 0.13 * cos(uv.y * TAU) * (0.8 + 0.2 * cos(x * 21.0)));
	return mix(vec3(x * size.x * 0.5 * narrow, -down, -deep), bundle, roll * roll);
}

void vertex() {
	vec3 here = shape(UV);
	vec3 right = shape(UV + vec2(0.02, 0.0)) - here;
	vec3 low = shape(UV + vec2(0.0, 0.02)) - here;
	VERTEX = here;
	NORMAL = normalize(cross(low, right));
}

void fragment() {
	vec3 c = mix(color, stripe, pennant ? step(0.5, UV.y) : 0.0);
	if (!pennant) {
		// Widths of cloth sewn together, old rain and a patch or two.
		float seam = abs(fract(UV.x * 5.0) - 0.5) * 2.0;
		c *= mix(0.72, 1.0, smoothstep(1.0, 0.955, seam));
		c *= 0.93 + 0.14 * fract(floor(UV.x * 5.0) * 0.618);
		float cloud = texture(grain_tex, UV * vec2(0.35, 0.5)).r;
		c *= mix(0.80, 1.10, cloud);
		vec2 patch_at = abs(UV - vec2(0.31, 0.62));
		float on_patch = step(patch_at.x, 0.045) * step(patch_at.y, 0.07);
		c = mix(c, c * vec3(0.82, 0.74, 0.66), on_patch);
		c *= mix(1.0, 0.75, smoothstep(0.975, 0.99, max(max(UV.x, 1.0 - UV.x), max(UV.y, 1.0 - UV.y))));
	}
	c *= 0.95 + 0.10 * texture(grain_tex, UV * size * 1.7).r;
	ALBEDO = c * mix(1.0, 0.72, wetness);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = c * 0.55;
	ROUGHNESS = 0.9;
}
