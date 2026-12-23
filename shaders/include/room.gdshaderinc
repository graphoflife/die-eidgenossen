// The one roofed room near the player, as a box in world space.
global uniform vec3 room_min;
global uniform vec3 room_max;

bool in_room(vec3 p) {
	return all(greaterThan(p, room_min)) && all(lessThan(p, room_max));
}

// Length of a view ray inside the room.
float way_through_room(vec3 from, vec3 dir, float dist) {
	vec3 inv = 1.0 / (dir + vec3(0.00001));
	vec3 a = (room_min - from) * inv;
	vec3 b = (room_max - from) * inv;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float enter = max(max(near.x, near.y), max(near.z, 0.0));
	float leave = min(min(far.x, far.y), min(far.z, dist));
	return max(leave - enter, 0.0);
}
