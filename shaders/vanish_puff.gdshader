shader_type spatial;
// Balls of thick white smoke that are eaten away from the rim, for what vanishes.
// COLOR.a = how much is left of a ball, COLOR.rgb = its tone.
render_mode depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying flat vec2 own;
varying flat float wide;

void vertex() {
	own = fract(vec2(float(INSTANCE_ID) * 0.618, float(INSTANCE_ID) * 0.377));
	float size = length(MODEL_MATRIX[0].xyz);
	wide = size;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float away = length(at);
	float lumps = texture(noise_tex, UV * 0.30 + own).r;
	float left = COLOR.a;
	// The rim is lumpy, and the ball falls apart instead of only growing pale.
	float body = 0.80 - away + (lumps - 0.5) * 0.42 - (1.0 - left) * 0.95;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 ball = vec3(at.x, -at.y, sqrt(max(1.0 - away * away, 0.05)));
	NORMAL = normalize(ball + up * 0.6);
	// Its own underside lies in a cool shade, so that the balls stand out from each other.
	ALBEDO = COLOR.rgb * mix(vec3(0.52, 0.56, 0.68), vec3(1.0), smoothstep(0.75, -0.55, at.y + away * 0.25));
	BACKLIGHT = vec3(0.10);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = smoothstep(0.0, 0.16, body) * smoothstep(0.0, 0.25, left) * 0.94;
	// No hard edge where a ball dips into the ground.
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	ALPHA *= smoothstep(0.0, wide * 0.30, VERTEX.z - behind.z / behind.w);
	// Close to the lens a ball would fill the picture.
	ALPHA *= smoothstep(0.3, 1.0, -VERTEX.z);
}
