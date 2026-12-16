shader_type canvas_item;

// The supplied illustration has the paper and pencil painted into the desk.
// Reveal matching wood from the same plank only beneath a collected object.
uniform bool paper_taken = false;
uniform bool pencil_taken = false;

float inside_edge(vec2 a, vec2 b, vec2 point) {
	vec2 edge = normalize(b - a);
	vec2 local = point - a;
	return edge.x * local.y - edge.y * local.x;
}

float paper_mask(vec2 p) {
	vec2 a = vec2(150., 205.);
	vec2 b = vec2(490., 155.);
	vec2 c = vec2(590., 350.);
	vec2 d = vec2(205., 416.);
	float edge = min(min(inside_edge(a,b,p), inside_edge(b,c,p)), min(inside_edge(c,d,p), inside_edge(d,a,p)));
	// Feather the paper's shadow without painting over the books, cup or desk rim.
	float mask = smoothstep(-12., 6., edge);
	mask *= smoothstep(0., 4., p.y + .19 * p.x - 235.);
	mask *= smoothstep(156., 162., p.y);
	return mask * smoothstep(0., 7., 456. - .165 * p.x - p.y);
}

void fragment() {
	vec2 desk_size = vec2(840., 473.);
	vec2 p = UV * desk_size;
	vec2 axis = vec2(122., -69.);
	vec2 local = p - vec2(585., 315.);
	float t = clamp(dot(local, axis) / dot(axis, axis), 0., 1.);
	float distance_to_pencil = length(local - t * axis);

	if (paper_taken) {
		// Mirror a clear strip of grain and follow the light from the window.
		float x = 58. + abs(mod(p.x, 160.) - 80.);
		float y = 261. + abs(mod(p.y + p.x * .15, 154.) - 77.) - x * .15;
		float illumination = .87 + .28 * smoothstep(180., 405., p.y) + .26 * smoothstep(230., 560., p.x);
		vec3 grain = texture(TEXTURE, vec2(x,y) / desk_size).rgb * illumination;
		float cover = paper_mask(p) * smoothstep(7., 15., distance_to_pencil);
		COLOR.rgb = mix(COLOR.rgb, grain, cover);
	}
	if (pencil_taken) {
		// Sample both sides of the pencil, keeping clear of the drawing.
		vec2 above = vec2(max(p.x - 10., 585.), p.y - 23.);
		vec2 below = vec2(max(p.x + 10., 589.), p.y + 24.);
		float side = smoothstep(-16., 16., dot(local, vec2(.492, .87)));
		vec3 wood = mix(texture(TEXTURE, above / desk_size).rgb, texture(TEXTURE, below / desk_size).rgb, side);
		COLOR.rgb = mix(wood, COLOR.rgb, smoothstep(12., 19., distance_to_pencil));
	}
}
