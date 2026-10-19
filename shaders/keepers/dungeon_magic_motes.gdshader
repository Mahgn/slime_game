shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float magic_time = 0.0;
varying vec4 mote_tint;
varying float mote_phase;
void vertex() {
	mote_tint = COLOR;
	mote_phase = UV2.x;
	VERTEX.y += sin(magic_time * 0.45 + UV2.x) * 0.10;
	VERTEX.x += sin(magic_time * 0.27 + UV2.x * 1.7) * 0.05;
}
void fragment() {
	float soft = 1.0 - smoothstep(0.02, 0.50, length(UV - vec2(0.5)));
	float breath = 0.60 + 0.25 * sin(magic_time * 0.62 + mote_phase);
	ALBEDO = mote_tint.rgb;
	ALPHA = soft * breath * 0.42;
}
