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

float paper(vec2 p) {
	vec2 a = vec2(155., 203.);
	vec2 b = vec2(489., 157.);
	vec2 c = vec2(587., 348.);
	vec2 d = vec2(209., 413.);
	return smoothstep(0., 4., min(min(inside_edge(a,b,p), inside_edge(b,c,p)), min(inside_edge(c,d,p), inside_edge(d,a,p))));
}

void fragment() {
	vec2 p = UV * vec2(840., 473.);
	float cover = paper_taken ? paper(p) : 0.;
	vec2 axis = vec2(122., -69.);
	vec2 start = vec2(585.,315.);
	float t = clamp(dot(p-start, axis)/dot(axis,axis), 0., 1.);
	if (pencil_taken) {
		cover = max(cover, 1. - smoothstep(13., 17., length(p-start-t*axis)));
	}
	// Mirrored sampling keeps adjoining strips of grain continuous.
	vec2 wood = vec2(67. + abs(mod(p.x, 170.)-85.), 241. + abs(mod(p.y + p.x*0.15, 126.)-63.) - (67. + abs(mod(p.x, 170.)-85.))*0.15);
	COLOR = mix(texture(TEXTURE, UV), texture(TEXTURE, wood / vec2(840., 473.)), cover);
}
