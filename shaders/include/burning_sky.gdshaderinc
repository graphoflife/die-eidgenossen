// The colours of a burning evening sky. The sun stands below the horizon of the
// valley, but still reaches the clouds from beneath, the high ones longest.
global uniform vec2 sky_fire;   // strength 0-1, height of the sun in degrees

// Gold, orange, deep red, crimson, violet, grey. s = degrees of sun over the
// horizon of the cloud itself.
vec3 fire_color(float s) {
	vec3 color = mix(vec3(0.085, 0.090, 0.165), vec3(0.27, 0.105, 0.19), smoothstep(-1.6, -0.3, s));
	color = mix(color, vec3(0.78, 0.070, 0.070), smoothstep(-0.5, 0.6, s));
	color = mix(color, vec3(1.38, 0.175, 0.050), smoothstep(0.5, 1.6, s));
	color = mix(color, vec3(1.62, 0.500, 0.130), smoothstep(1.4, 3.0, s));
	return mix(color, vec3(1.62, 0.960, 0.520), smoothstep(2.8, 5.0, s));
}

// How far the sun stands above the horizon of a cloud this high (kilometres)
// in this direction. Towards the sun it is lit a little longer.
float sun_over_cloud(float height, vec3 dir, vec3 sun) {
	float facing = dot(normalize(dir.xz + 0.0001), normalize(sun.xz + 0.0001));
	return sky_fire.y + 1.35 * sqrt(max(height, 0.0)) + facing * 1.1 * smoothstep(1.0, 0.1, abs(dir.y));
}

// Lets a cloud catch fire: its lit side and, darker and redder, its belly.
void set_on_fire(inout vec3 lit_color, inout vec3 belly, float height, vec3 dir, vec3 sun) {
	float share = sky_fire.x * smoothstep(7.0, 2.0, sky_fire.y) * smoothstep(-11.0, -7.0, sky_fire.y);
	if (share <= 0.001) {
		return;
	}
	float s = sun_over_cloud(height, dir, sun);
	lit_color = mix(lit_color, fire_color(s), share);
	belly = mix(belly, fire_color(s - 1.1) * 0.62, share * 0.92);
}
