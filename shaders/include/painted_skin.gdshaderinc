// The calm skin of all people, for face, neck, arms and hands alike: smooth, without spots or pores.
// Needs person_light.gdshaderinc.
const vec3 PAINTED_GLOW = vec3(0.026, 0.017, 0.012);
const float PAINTED_ROUGH = 0.66;
const float PAINTED_SHINE = 0.10;

// warm: 0-1.5, on cheeks, nose, ears and fingers.
vec3 painted_skin(vec3 skin, float warm) {
	vec3 color = skin * SKIN_WARM * 1.13;
	return mix(color, color * vec3(1.05, 0.72, 0.66), warm * 0.26);
}

vec3 old_skin(vec3 color, float years) {
	return mix(color, vec3(dot(color, vec3(0.35, 0.50, 0.15))) * vec3(1.32, 0.92, 0.72), 0.38 * smoothstep(0.5, 1.0, years));
}
