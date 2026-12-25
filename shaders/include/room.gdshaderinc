// The one roofed room near the player: a box in world space, turned around its middle.
global uniform vec3 room_min;
global uniform vec3 room_max;
global uniform vec2 room_turn;   // cosine and sine

vec3 along_room(vec3 way) {
	return vec3(way.x * room_turn.x - way.z * room_turn.y, way.y, way.x * room_turn.y + way.z * room_turn.x);
}

vec3 seen_from_room(vec3 p) {
	vec3 middle = (room_min + room_max) * 0.5;
	return middle + along_room(p - middle);
}

bool in_room(vec3 p) {
	vec3 at = seen_from_room(p);
	return all(greaterThan(at, room_min)) && all(lessThan(at, room_max));
}

// Length of a view ray inside the room.
float way_through_room(vec3 from, vec3 dir, float dist) {
	vec3 inv = 1.0 / (along_room(dir) + vec3(0.00001));
	vec3 start = seen_from_room(from);
	vec3 a = (room_min - start) * inv;
	vec3 b = (room_max - start) * inv;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float enter = max(max(near.x, near.y), max(near.z, 0.0));
	float leave = min(min(far.x, far.y), min(far.z, dist));
	return max(leave - enter, 0.0);
}
