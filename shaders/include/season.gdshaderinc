// The time of year, together 1: x = spring, y = summer, z = autumn, w = winter.
// Owned by the autoload Season. Include this instead of naming the global again,
// so that several includes can use it in one shader.
#ifndef SEASON_KNOWN
#define SEASON_KNOWN
global uniform vec4 season;

vec3 by_season(vec3 spring, vec3 summer, vec3 autumn, vec3 winter) {
	return spring * season.x + summer * season.y + autumn * season.z + winter * season.w;
}
#endif
