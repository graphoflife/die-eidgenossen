shader_type sky;
// The backdrop of the lab: floor and distance melt into the same light, a
// little cooler overhead. The blue begins above the snow hill, or its top would
// stand out as a pale block in the distance.

uniform vec3 far : source_color = vec3(0.88, 0.90, 0.92);
uniform vec3 above : source_color = vec3(0.70, 0.77, 0.84);

void sky() {
	COLOR = mix(far, above, smoothstep(0.26, 0.90, EYEDIR.y));
}
