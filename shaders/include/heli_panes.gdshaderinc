// Distance to the panes of the helicopter, below 0 inside; place on it in metres.

float heli_box(vec2 p, vec2 low, vec2 high, float round_) {
	vec2 q = abs(p - (low + high) * 0.5) - (high - low) * 0.5 + round_;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_;
}

float heli_panes(vec3 place) {
	vec2 p = place.zy;
	// The big bubble in front, up over the head, with a thin post in the middle.
	float sill = 1.20 - 0.10 * (p.x + 1.2);
	float bubble = max(max(p.x + 1.02 + (p.y - 1.3) * -0.12, sill - p.y), p.y - 2.30);
	bubble = max(bubble, 0.035 - abs(place.x));
	// Doors of the crew and of the cabin.
	float front = heli_box(p, vec2(-0.86, 1.22), vec2(-0.08, 2.14), 0.12);
	float rear = heli_box(p, vec2(0.10, 1.40), vec2(0.98, 2.10), 0.12);
	// No doors in the roof.
	float side = max(min(front, rear), 0.45 - abs(place.x));
	return min(bubble, side);
}
