shader_type canvas_item;
void fragment(){
	vec4 c = COLOR;
	float warm = c.r - c.b;
	c.a *= smoothstep(-0.005,0.045,warm);
	COLOR = c;
}
