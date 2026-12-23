shader_type fog;
// Fog near the camera. It receives shadows, which gives light shafts.
#include "include/fog_height.gdshaderinc"

#include "include/room.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear;
global uniform vec2 wind_travel;
uniform float base_density = 0.001;
uniform float fog_density = 0.0;
uniform float fog_top = 40.0;
uniform vec3 mist_color = vec3(1.0);

void fog() {
	vec3 p = WORLD_POSITION;
	vec2 drift = (p.xz - wind_travel) * 0.011 + vec2(p.y * 0.013, -p.y * 0.017);
	float wisps = smoothstep(0.25, 0.8, textureLod(noise_tex, drift, 0.0).r) * 1.7;
	DENSITY = base_density + fog_density * wisps * fog_at_height(p.y, fog_top);
	if (in_room(p)) {
		DENSITY = 0.022;  // hearth smoke
	}
	ALBEDO = mist_color;
}
