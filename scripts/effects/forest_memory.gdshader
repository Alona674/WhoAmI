shader_type canvas_item;
render_mode unshaded;

// Sample only the current illustration. Coordinates exclude the sheet dividers.
uniform sampler2D album : source_color, filter_linear, repeat_disable;
uniform vec4 crop;
uniform float exposure = 0.0;
uniform float warmth = 1.0;
uniform float grain_frame = 0.0;

float noise(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	vec3 paint = texture(album,crop.xy+UV*crop.zw).rgb;
	float light = dot(paint, vec3(0.299,0.587,0.114));
	vec3 umber = vec3(0.094,0.068,0.104);
	vec3 honey = mix(vec3(0.84,0.86,0.90),vec3(1.,0.825,0.58),warmth);
	vec3 print_color = mix(umber,honey,smoothstep(0.,1.,light));
	vec3 aged = mix(paint,print_color,0.47);
	vec2 edge = abs(2.0*UV-1.);
	float vignette = smoothstep(0.42,1.53,length(edge));
	float grain = noise(floor(FRAGCOORD.xy)+grain_frame) - 0.5;
	aged = mix(aged,umber*0.52,0.59*vignette) + grain*0.032;
	float veil = smoothstep(0.0,1.0,exposure);
	COLOR = vec4(mix(vec3(0.050,0.043,0.063),aged,veil),1.0);
}
