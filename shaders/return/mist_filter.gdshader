shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Exact separable tent [1 2 3 2 1] / 9 on the landscape texel grid.
// The outside taps pair weights 1 and 2 through linear sampling. Include
// one extra texel on all sides for interpolation during the final scroll.
void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * (4.0 / 3.0);
	vec2 uv = UV + (2.0 * UV - 1.0) * TEXTURE_PIXEL_SIZE;
	vec4 sum = vec4(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			sum += texture(TEXTURE, uv + vec2(float(x), float(y)) * step_uv);
		}
	}
	COLOR = sum / 9.0;
}
