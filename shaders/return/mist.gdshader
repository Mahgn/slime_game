shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec2 scroll;

void fragment() {
	// Interpolate adjacent filtered texels, excluding the one-texel guard band.
	vec2 uv = (UV - scroll) * (1.0 - 2.0 * TEXTURE_PIXEL_SIZE) + TEXTURE_PIXEL_SIZE;
	COLOR = texture(TEXTURE, uv);
}
