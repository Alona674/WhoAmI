shader_type canvas_item;
uniform float stride = 0.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 uv = UV;
	float skirt = smoothstep(770.0, 1000.0, UV.y / TEXTURE_PIXEL_SIZE.y);
	uv.x += 8.0 * TEXTURE_PIXEL_SIZE.x * skirt * stride * sin(TIME * 10.0);
	COLOR = texture(TEXTURE, uv) * tint;
}
