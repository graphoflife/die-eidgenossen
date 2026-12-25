// Colours of the painted land: the big map and the small round one while playing.
const vec3 PAINTED_WATER = vec3(0.135, 0.265, 0.345);
const vec3 PAINTED_SHORE = vec3(0.62, 0.70, 0.66);

// height: metres above the sea.
vec3 painted_land(float height) {
	vec3 land = mix(vec3(0.335, 0.400, 0.205), vec3(0.470, 0.475, 0.270), smoothstep(420.0, 900.0, height));
	land = mix(land, vec3(0.590, 0.530, 0.375), smoothstep(900.0, 1700.0, height));
	land = mix(land, vec3(0.560, 0.520, 0.470), smoothstep(1700.0, 2300.0, height));
	return mix(land, vec3(0.900, 0.890, 0.850), smoothstep(2400.0, 3100.0, height));
}

// slope: rise per metre to the east and to the north. Light from the north-west:
// warm where it falls, blue in the shade.
vec3 painted_light(vec2 slope) {
	vec3 n = normalize(vec3(-slope.x, 1.0, slope.y));
	return mix(vec3(0.24, 0.27, 0.40), vec3(1.16, 1.08, 0.94), smoothstep(0.05, 0.98, dot(n, normalize(vec3(-0.62, 0.78, -0.55)))));
}
