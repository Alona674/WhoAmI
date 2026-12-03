shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0);
uniform bool right_page;
uniform vec4 paper_rect;

// Work in page coordinates, with the free lower corner at (1, 1).
void fragment() {
	vec2 p = vec2(right_page ? UV.x : 1.0 - UV.x, UV.y);
	vec2 n = normalize(vec2(1.0, 0.44 * (1.0 - progress)));
	float crease = mix(n.x + n.y, -0.55, progress);
	float distance_to_fold = dot(p, n) - crease;
	vec2 back = p - 2.0 * distance_to_fold * n;
	float rim = min(1.0 - back.x, 1.0 - back.y);
	float shadow = 1.0 - smoothstep(0.0, 0.09, -rim);
	float bend = exp(-abs(distance_to_fold) * 12.0);
	vec2 uv = paper_rect.xy + UV * paper_rect.zw;
	vec3 next_sheet = texture(TEXTURE, uv).rgb;
	// As the corner rolls back, the reverse side catches a band of light.
	vec2 reverse_uv = vec2(right_page ? back.x : 1.0 - back.x, back.y);
	vec3 underside = texture(TEXTURE, paper_rect.xy + (0.13 + 0.74 * reverse_uv) * paper_rect.zw).rgb;
	underside *= 0.92 + 0.18 * bend - 0.15 * smoothstep(0.0, 0.45, -distance_to_fold);
	vec4 folded = mix(vec4(0.18, 0.09, 0.035, 0.38 * shadow),
		vec4(underside, 1.0), smoothstep(-0.002, 0.002, rim));
	vec4 revealed = vec4(next_sheet * (1.0 - 0.32 * bend), 1.0);
	COLOR = mix(folded, revealed, smoothstep(-0.002, 0.002, distance_to_fold));
}
