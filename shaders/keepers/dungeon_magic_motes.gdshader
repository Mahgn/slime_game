shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float magic_time = 0.0;
uniform float rising_motes = 0.0;
varying vec4 mote_tint;
varying float mote_phase;
varying float rise_phase;
void vertex() {
	mote_tint = COLOR;
	mote_phase = UV2.x;
	rise_phase=fract(magic_time*0.045+UV2.x*0.17);
	float rise=(rise_phase-0.5)*0.80;
	VERTEX.y += mix(sin(magic_time * 0.45 + UV2.x) * 0.10,rise,rising_motes);
	VERTEX.x += sin(magic_time * 0.27 + UV2.x * 1.7) * 0.05;
}
void fragment() {
	float soft = 1.0 - smoothstep(0.02, 0.50, length(UV - vec2(0.5)));
	float breath = 0.60 + 0.25 * sin(magic_time * 0.62 + mote_phase);
	ALBEDO = mote_tint.rgb;
	float envelope=smoothstep(0.0,0.15,rise_phase)*(1.0-smoothstep(0.82,1.0,rise_phase));
	ALPHA = soft * breath * 0.42 * mix(1.0,envelope,rising_motes);
}
