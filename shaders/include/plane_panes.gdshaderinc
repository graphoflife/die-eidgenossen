// Distance to the panes of the cabin, below 0 inside; place on the aeroplane, metres.

float pane_box(vec2 p, vec2 low, vec2 high, float round_) {
	vec2 q = abs(p - (low + high) * 0.5) - (high - low) * 0.5 + round_;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_;
}

float panes(vec3 place) {
	vec2 p = place.zy;
	// The windscreen leans back and goes over the top.
	float front = pane_box(vec2(p.x + (p.y - 1.40) * -0.10, p.y), vec2(-1.22, 1.36), vec2(-0.66, 2.60), 0.05);
	float side = pane_box(p, vec2(-0.54, 1.44), vec2(0.42, 2.07), 0.09);
	// The rear one ends in a point.
	float rear = max(pane_box(p, vec2(0.52, 1.46), vec2(1.20, 2.04), 0.08), (p.y - 2.10 + (p.x - 0.52) * 0.75) * 0.8);
	return min(front, min(side, rear));
}
