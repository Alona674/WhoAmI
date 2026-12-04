shader_type canvas_item;

// Pixel coordinates in the room texture. The strip below floor_edge is
// replaced with wood sampled from an unobstructed part of that same floor.
uniform float floor_edge;
uniform vec4 wood_region;
varying vec4 sprite_modulate;

void vertex() {
	sprite_modulate = COLOR;
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	if (pixel.y >= floor_edge) {
		float depth = pixel.y - floor_edge;
		vec2 edge_uv = vec2(UV.x, (floor_edge - 0.5) * TEXTURE_PIXEL_SIZE.y);
		vec3 edge = texture(TEXTURE, edge_uv).rgb;
		// Interpolate the lighting across the seam so small marks at the
		// edge, such as the ends of rug threads, do not become streaks.
		const float light_sample_span = 96.0;
		float sample_index = pixel.x / light_sample_span;
		float sample_width = light_sample_span * TEXTURE_PIXEL_SIZE.x;
		vec2 left_sample = vec2(floor(sample_index) * sample_width, edge_uv.y);
		vec2 right_sample = left_sample + vec2(sample_width, 0.0);
		vec3 floor_light = mix(
			texture(TEXTURE, left_sample).rgb, texture(TEXTURE, right_sample).rgb, fract(sample_index)
		);

		float plank_x = 1.0 - abs(mod(pixel.x / wood_region.z, 2.0) - 1.0);
		float plank_y = depth / (1.0 / TEXTURE_PIXEL_SIZE.y - floor_edge);
		vec2 tile = vec2(plank_x, plank_y);
		vec2 wood_uv = (wood_region.xy + tile * wood_region.zw) * TEXTURE_PIXEL_SIZE;
		vec2 base_uv = (wood_region.xy + 0.5 * wood_region.zw) * TEXTURE_PIXEL_SIZE;
		vec3 grain = texture(TEXTURE, wood_uv).rgb - texture(TEXTURE, base_uv).rgb;
		float fade_in = smoothstep(0.0, 12.0, depth);
		COLOR = vec4(mix(edge, floor_light + 0.65 * grain, fade_in), 1.0) * sprite_modulate;
	}
}
