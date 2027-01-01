#include "season.gdshaderinc"
#include "climate.gdshaderinc"

// Old winter snow left in hollows near the pass, in spring only. Snow that
// falls or lies all winter comes from the weather system.
float old_snow(vec2 xz, float height, sampler2D noise) {
	height *= climate_share;
	float n = textureLod(noise, xz * 0.0125 + 0.13, 0.0).r + (textureLod(noise, xz * 0.09, 0.0).r - 0.5) * 0.16;
	return smoothstep(0.0, 0.035, n - mix(1.0, 0.54, smoothstep(215.0, 400.0, height))) * season.x;
}

// Meadow of a dry inner valley, thin and golden from June on, and the brown green of a bog. Both 0-1.
vec3 wild_meadow(vec3 meadow, float dry, float bog) {
	float light = dot(meadow, vec3(0.30, 0.60, 0.10));
	vec3 steppe = by_season(vec3(1.30, 1.06, 0.36), vec3(1.44, 1.20, 0.56), vec3(1.50, 1.14, 0.50), vec3(1.40, 1.16, 0.70)) * (light * 0.55 + 0.055);
	vec3 moor = by_season(vec3(1.25, 0.92, 0.40), vec3(1.02, 1.00, 0.34), vec3(1.55, 0.92, 0.32), vec3(1.40, 1.04, 0.56)) * (light * 0.75 + 0.022);
	return mix(mix(meadow, steppe, dry * 0.85), moor, bog * 0.85);
}

#ifndef SHRUBS
#define SHRUBS 0.8  // how strongly the dwarf shrubs of the heights show
#endif
// Meadow colour, shared by ground and grass blades so that they always match.
// Spring: emerald where it is wet, moss and olive elsewhere, here and there
// last year's straw. Summer: deeper, with ripe grass turning to straw. Autumn:
// olive and ochre. Winter: pale straw where no snow lies. Up on the pass olive
// turf between dark heather.
vec3 meadow_color(vec2 xz, float height, sampler2D noise) {
	height *= climate_share;
	float large = textureLod(noise, xz * 0.0031, 0.0).r;
	// Two sizes, turned against each other: one alone repeats every 48 metres, which shows from above.
	float small = clamp((textureLod(noise, xz * 0.021 + 0.4, 0.0).r + textureLod(noise, vec2(xz.x * 0.83 + xz.y * 0.56, xz.y * 0.83 - xz.x * 0.56) * 0.0067 + 0.17, 0.0).r - 1.0) * 0.75 + 0.5, 0.0, 1.0);
	float high = smoothstep(150.0, 340.0, height);
	float fresh = smoothstep(0.16, 0.44, large * 0.65 + small * 0.35);
	fresh *= 1.0 - 0.40 * high * (1.0 - season.y * 0.7);
	vec3 dry = by_season(vec3(0.106, 0.122, 0.034), vec3(0.158, 0.146, 0.046), vec3(0.132, 0.116, 0.038), vec3(0.205, 0.172, 0.098));
	dry = mix(dry, by_season(vec3(0.068, 0.102, 0.034), vec3(0.074, 0.112, 0.032), vec3(0.132, 0.090, 0.032), vec3(0.150, 0.118, 0.066)), high);
	// Dwarf shrubs: bilberry and heather, wine red before they turn green and again in autumn.
	float shrubs = smoothstep(0.50, 0.62, small) * smoothstep(200.0, 320.0, height) * SHRUBS;
	dry = mix(dry, by_season(vec3(0.082, 0.044, 0.034), vec3(0.046, 0.074, 0.024), vec3(0.150, 0.040, 0.026), vec3(0.074, 0.046, 0.036)), shrubs);
	vec3 damp = by_season(mix(vec3(0.024, 0.088, 0.020), vec3(0.046, 0.128, 0.026), small),
			mix(vec3(0.020, 0.072, 0.014), vec3(0.042, 0.106, 0.018), small),
			mix(vec3(0.038, 0.076, 0.018), vec3(0.070, 0.104, 0.024), small),
			mix(vec3(0.094, 0.094, 0.046), vec3(0.150, 0.132, 0.070), small));
	vec3 lush = by_season(mix(vec3(0.042, 0.096, 0.017), vec3(0.074, 0.138, 0.024), small),
			mix(vec3(0.044, 0.090, 0.015), vec3(0.092, 0.126, 0.026), small),
			mix(vec3(0.062, 0.086, 0.020), vec3(0.106, 0.114, 0.029), small),
			mix(vec3(0.130, 0.116, 0.060), vec3(0.186, 0.156, 0.086), small));
	vec3 green = mix(damp, lush, smoothstep(0.36, 0.60, large + (small - 0.5) * 0.3) * 0.8 + 0.2 * high);
	// Ripe summer grass and fading autumn grass stand in broad drifts.
	fresh *= 1.0 - (season.y * 0.55 + season.z * 0.45) * smoothstep(0.50, 0.70, large * 0.5 + small * 0.5);
	return mix(dry, green, fresh) * (0.72 + 0.56 * small);
}
