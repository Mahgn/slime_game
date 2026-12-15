shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec2 scroll;

// Tent kernel [1,2,3,2,1] applied to the half-resolution landscape before
// upsampling. Pair neighbouring texels at the current subpixel phase to keep
// fine lights and waterfalls smooth at non-integer window scales.
void fragment() {
	vec2 uv = UV - scroll;
	vec2 f = fract(uv / TEXTURE_PIXEL_SIZE - 0.5);
	vec2 origin = uv - f * TEXTURE_PIXEL_SIZE;
	vec2 lo = 3.0 - 2.0*f;
	vec2 hi = 1.0 + 2.0*f;
	vec2 a = origin - (1.0 + (1.0-f)/lo) * TEXTURE_PIXEL_SIZE;
	vec2 b = origin + (2.0+f) * 0.2 * TEXTURE_PIXEL_SIZE;
	vec2 c = origin + (2.0 + f/hi) * TEXTURE_PIXEL_SIZE;
	// Colour and coverage stay premultiplied through both axes.
	vec4 top = lo.x*texture(TEXTURE,a) + 5.0*texture(TEXTURE,vec2(b.x,a.y)) + hi.x*texture(TEXTURE,vec2(c.x,a.y));
	vec4 mid = lo.x*texture(TEXTURE,vec2(a.x,b.y)) + 5.0*texture(TEXTURE,b) + hi.x*texture(TEXTURE,vec2(c.x,b.y));
	vec4 low = lo.x*texture(TEXTURE,vec2(a.x,c.y)) + 5.0*texture(TEXTURE,vec2(b.x,c.y)) + hi.x*texture(TEXTURE,c);
	COLOR = (top*lo.y + mid*5.0 + low*hi.y) / 81.0;
}
