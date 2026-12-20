shader_type canvas_item;

varying float strength;
void vertex() {
	strength = COLOR.a;
}

void fragment() {
	// Feather the projected silhouette in screen space, independent of atlas scale.
	vec2 dx = dFdx(UV) * 1.5;
	vec2 dy = dFdy(UV) * 1.5;
	float coverage = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			coverage += texture(TEXTURE, UV + float(x) * dx + float(y) * dy).a;
		}
	}
	COLOR = vec4(0.083, 0.047, 0.116, strength * 0.56 * coverage / 9.0);
}
