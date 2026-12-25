// Distance to the panes of the car "Murmeli", below 0 inside; place on it in metres.

float car_box(vec2 p, vec2 low, vec2 high, float round_) {
	vec2 q = abs(p - (low + high) * 0.5) - (high - low) * 0.5 + round_;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_;
}

float car_panes(vec3 place) {
	vec2 p = place.zy;
	float x = abs(place.x);
	// The pillar in front leans back from the bonnet to the roof.
	float lean = (p.x + 0.98 - (p.y - 1.02) * 1.42) * 0.576;
	float screen = max(max(p.x + 0.13, 1.045 - p.y), x - 0.70 + (p.y - 1.04) * 0.30);
	// Side: one long pane, parted by a post behind the door.
	float side = car_box(p, vec2(-0.98, 1.04), vec2(1.22, 1.455), 0.07);
	side = max(max(side, 0.085 - lean), 0.035 - abs(p.x - 0.36));
	side = max(side, (p.x - 1.22 + (p.y - 1.04) * 0.55) * 0.87);
	side = max(side, 0.55 - x);
	float back = max(max(1.27 + (1.45 - p.y) * 0.35 - p.x, 1.08 - p.y), max(p.y - 1.44, x - 0.56));
	return min(screen, min(side, back));
}
