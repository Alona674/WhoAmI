shader_type canvas_item;
uniform float opening = 0.0;
void fragment() {
	vec2 uv = UV;
	float x = uv.x * 2.0 - 1.0;
	float page = cos(opening * PI);
	float arc = sin(opening * PI);
	float lit = 1.0;
	vec4 result = texture(TEXTURE, uv);
	if (x < min(page, 0.0)) {
		result.a = 0.0;
	} else if (x * page > 0.0 && abs(x) <= abs(page)) {
		float along = x / page;
		uv.y = 0.5 + (uv.y - 0.5) / (1.0 + 0.09 * arc * along);
		uv.x = 0.5 - 0.5 * along;
		result = texture(TEXTURE, uv);
		if (page > 0.0) {
			float border = min(min(uv.y,1.0-uv.y), min(along,1.0-along)*0.5);
			vec3 leather = vec3(0.36,0.16,0.105) * result.r;
			result.rgb = mix(leather, result.rgb, 1.0-smoothstep(0.001,0.004,abs(border-0.058)));
		}
		lit -= arc * (0.32 - 0.2 * along);
	} else {
		lit -= 0.4 * arc * exp(-6.0 * abs(x-max(page,0.0)));
	}
	COLOR = vec4(result.rgb * lit, result.a);
}
