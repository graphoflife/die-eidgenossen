shader_type spatial;
// Flying snow: soft round puffs that take the light like the ground they come
// from, bright from every side. Always towards the viewer.
render_mode depth_draw_never, cull_disabled, shadows_disabled;
#include "include/snow.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 lit_pos;
varying flat vec2 own;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = MODEL_MATRIX[3].xyz;
	own = fract(vec2(float(INSTANCE_ID) * 0.618, float(INSTANCE_ID) * 0.377));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float away = length(at);
	// Torn like real powder, no balls.
	float torn = texture(noise_tex, UV * 0.22 + own).r;
	float puff = smoothstep(1.0, 0.15, away + (0.5 - torn) * 1.5) * smoothstep(1.0, 0.8, away);
	// Round, so that one side lies in the shade and it stands out from the snow.
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 ball = vec3(at.x, -at.y, sqrt(max(1.0 - away * away, 0.05)));
	NORMAL = normalize(ball + up * 0.5 + (torn - 0.5) * 1.2);
	ALBEDO = SNOW_COLOR * vec3(0.93, 0.98, 1.06) * COLOR.rgb;
	BACKLIGHT = vec3(0.26);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = puff * COLOR.a;
	// Close to the lens a puff would fill the picture.
	ALPHA *= smoothstep(0.5, 1.8, -VERTEX.z);
}
