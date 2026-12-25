// A little light of the night sky for whoever flies: mountains in the shadow of the
// moon would be black holes in the land. See night_fill in world_stream.gd.
uniform float night_fill = 0.0;
global uniform vec3 sky_ambient;

vec3 glow_of_night(vec3 color, vec3 sun) {
	return color * sky_ambient * vec3(0.9, 1.0, 1.0) * night_fill * smoothstep(-0.08, -0.20, sun.y);
}
