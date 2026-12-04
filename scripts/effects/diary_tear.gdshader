shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

// Margins follow the two illustrated sheets in diary_blank.png.
float sheet_distance(vec2 p, float side) {
	float y = clamp((p.y - 0.11) / 0.69, 0.0, 1.0);
	float spine = mix(0.493, 0.488, y);
	float outer = side < 0.0 ? mix(0.125, 0.102, y) : mix(0.874, 0.900, y);
	float fibers = 0.002 * sin(p.y * 391.0) + 0.0014 * sin(p.y * 1171.0);
	float inside = side * (p.x - spine) - 0.023 - fibers;
	float top = 0.103 + 0.014 * pow(abs(p.x - 0.49) * 2.5, 2.0);
	return min(min(inside, side * (outer - p.x)), min(p.y - top, 0.798 - p.y));
}

// Extend the drawing area so the sheets leave through the screen edge.
void vertex() {
	if (UV.y < 0.5) {
		VERTEX.y -= 120.0;
		UV.y -= 120.0 / 966.0;
	}
}

void fragment() {
	float side = UV.x < 0.49 ? -1.0 : 1.0;
	// The right sheet stays flat until the left sheet has cleared the book.
	float t = clamp((progress - (side > 0.0 ? 0.53 : 0.0)) / 0.47, 0.0, 1.0);
	float pull = smoothstep(0.0, 0.24, t);
	float front = mix(0.04, 1.08, smoothstep(0.18, 0.74, t));
	float flight = pow(max(0.0, (t - 0.68) / 0.28), 2.0);
	float released = smoothstep(-0.02, 0.42, front - UV.y);
	float edge = abs(UV.x - 0.49) * 2.5;
	float lift = pull * edge * edge * 0.018 + released * 0.085;
	vec2 p = UV + vec2(side * (lift * 0.24 - released * 0.073 - flight * 0.17),
		lift + flight * (0.95 + 0.3 * edge));
	p.y += 0.008 * sin(edge * 8.0 + t * 9.0) * released;
	float dist = sheet_distance(p, side);
	float mask = smoothstep(-0.0006, 0.0006, dist);
	vec4 paper = texture(TEXTURE, p);
	float shadow = smoothstep(-0.038, 0.0, dist) * pull;
	float wave = exp(-100.0 * abs(p.y - front)) * pull;
	paper.rgb *= 1.0 + 0.08 * sin(edge * 7.0) * pull - 0.18 * wave;
	float torn = 1.0 - smoothstep(0.0, 0.0035, dist);
	paper.rgb = mix(paper.rgb, vec3(1.0, 0.93, 0.78), torn * released);
	vec4 layer = vec4(mix(vec3(0.15, 0.065, 0.02), paper.rgb, mask), max(mask, shadow * 0.46));
	COLOR = mix(texture(TEXTURE, UV), layer, smoothstep(0.0, 0.075, progress));
}
