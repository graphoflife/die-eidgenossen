// Cloudless sky colour, shared by the sky and the distance fog so that
// far mountains fade into exactly the sky behind them.
#include "burning_sky.gdshaderinc"
global uniform vec3 sky_zenith;
global uniform vec3 sky_horizon;
global uniform float sky_pastel;        // 0 = plain sky, 1 = full dawn / dusk colours
global uniform float sky_pastel_light;  // brightness of those colours

#include "sky_gradient_colors.gdshaderinc"
