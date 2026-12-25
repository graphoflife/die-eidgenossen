shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Copies the map of mountain shadows and adds the shadows of drifting clouds.
// Red = height of the shadow edge / 1000, green = light that passes the clouds,
// blue = the clouds themselves seen from below, over a wider square, for water.
#include "include/cloud_field.gdshaderinc"
#include "include/cloud_sheets.gdshaderinc"
uniform sampler2D mountains : repeat_disable, filter_linear;
uniform sampler2D cloud_map : repeat_enable, filter_linear;
uniform vec2 to_cloud;       // from a spot on the land to the cloud above it in the light, km
uniform vec2 cloud_travel;   // km
uniform float cloud_cover = 0.0;
uniform float strength = 0.6;
uniform sampler2D cell_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float layered = 0.0;
uniform float fleece = 0.0;
uniform bool nothing_yet = false; // the mountains are not drawn yet: light everywhere
uniform float reach;         // half the side of the mapped square, metres
const float SKY_WIDER = 4.0; // also in cloud_mirror.gdshaderinc

void fragment() {
	vec2 km = (UV * 2.0 - 1.0) * reach * 0.001;
	float shade = smoothstep(0.02, 0.45, cloud_top(km + to_cloud - cloud_travel, cloud_map, cloud_cover));
	float above = smoothstep(0.0, 0.30, cloud_top(km * SKY_WIDER - cloud_travel, cloud_map, cloud_cover));
	float light = 1.0 - strength * shade;
	if (layered > 0.01) {
		light *= 1.0 - 0.72 * smoothstep(0.0, 0.16, layer_depth(km + to_cloud - cloud_travel, cell_tex, noise_tex, layered));
		above = max(above, smoothstep(0.0, 0.13, layer_depth(km * SKY_WIDER - cloud_travel, cell_tex, noise_tex, layered)) * 0.8);
	}
	if (fleece > 0.01) {
		// High and thin: only a breath of shade.
		light *= 1.0 - 0.16 * smoothstep(0.0, 0.5, fleece_depth(km + to_cloud * 2.3 - cloud_travel * 0.7, cell_tex, noise_tex, fleece));
		above = max(above, smoothstep(0.0, 0.3, fleece_depth(km * SKY_WIDER * 2.3 - cloud_travel * 0.7, cell_tex, noise_tex, fleece)) * 0.7);
	}
	// Whatever comes in, only honest light goes out: a value that is infinite or not a
	// number fails both comparisons. One such spot would make all land behind it black.
	light = light >= 0.0 && light <= 1.0 ? light : 1.0;
	above = above >= 0.0 && above <= 1.0 ? above : 0.0;
	COLOR = nothing_yet ? vec4(-0.7, 1.0, 0.0, 1.0) : vec4(textureLod(mountains, UV, 0.0).r, light, above, 1.0);
}
