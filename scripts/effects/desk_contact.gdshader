shader_type canvas_item;

void fragment() {
	float mask = smoothstep(0.0, 0.045, COLOR.r - COLOR.b);
	COLOR = vec4(0.13, 0.06, 0.12, mask * COLOR.a * 0.45);
}
