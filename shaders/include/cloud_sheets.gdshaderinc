// Clouds that lie in thin sheets: fleecy rows and broken layers. Shared by the
// sky, by the clouds in space (clouds_march.glsl, a compute shader: no uniforms here), by the
// shadows on the land and by the light shafts in the air, so that all of them agree. Cells come
// from cloud_cells.gd. Lengths in kilometres.
const float CELLS_ACROSS = 28.0;
const float LAYER_CELL = 1.35;     // width of one cloud in it
const float FLEECE_BASE = 4.0;    // fleecy rows
const float FLEECE_CELL = 0.44;

// Kilometres of cloud above this spot, about 0 to 0.6; negative in a gap.
float layer_depth(vec2 km, sampler2D cells, sampler2D noise, float amount) {
	// Only the broad waves of the noise, or everything would swirl.
	vec2 bend = vec2(textureLod(noise, km * 0.019, 4.0).r, textureLod(noise, km.yx * 0.019 + 0.5, 4.0).r) - 0.5;
	// Long rolls across the wind.
	vec2 at = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * (km + bend * 3.4);
	vec2 uv = at * vec2(0.72, 1.20) / (LAYER_CELL * CELLS_ACROSS);
	float cell = textureLod(cells, uv, 0.0).r + (textureLod(cells, uv * 2.7 + 0.3, 0.0).r - 0.6) * 0.34;
	float frayed = textureLod(noise, km * 0.41, 0.0).r - 0.5;
	float field = textureLod(noise, km * 0.017 + 0.27, 2.0).r - 0.5;
	return cell * 0.80 + frayed * 0.26 + field * 0.95 - mix(1.35, 0.36, amount);
}

// 0 = open sky, 1 = the middle of a tuft.
float fleece_depth(vec2 km, sampler2D cells, sampler2D noise, float amount) {
	vec2 bend = vec2(textureLod(noise, km * 0.021, 0.0).r, textureLod(noise, km.yx * 0.021 + 0.5, 0.0).r) - 0.5;
	vec2 at = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * km + bend * 4.2;
	float cell = textureLod(cells, at * vec2(0.82, 1.12) / (FLEECE_CELL * CELLS_ACROSS), 0.0).r;
	cell += (textureLod(noise, km * 0.62, 0.0).r - 0.5) * 0.45;
	// Rows, and wide fields with open sky between them.
	float rows = 0.5 + 0.5 * sin(at.y * 5.2 + bend.x * 9.0);
	float field = textureLod(noise, km * 0.0135 + 0.11, 0.0).r;
	float room = (rows - 0.55) * 0.26 + (field - 0.5) * 1.7;
	return cell + room - mix(1.45, 0.46, amount);
}
