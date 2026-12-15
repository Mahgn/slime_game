shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float magic_time = 0.0;
varying vec4 veil_tint;
varying float veil_kind;

float veil_hash(vec2 p) { return fract(sin(dot(p,vec2(17.13,3.71)))*157.31); }
float veil_noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(veil_hash(i),veil_hash(i+vec2(1,0)),f.x),mix(veil_hash(i+vec2(0,1)),veil_hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { veil_tint=COLOR; veil_kind=UV2.y; }
void fragment() {
	float edges=smoothstep(0.0,0.20,UV.x)*(1.0-smoothstep(0.80,1.0,UV.x));
	float vertical=smoothstep(0.0,0.24,UV.y)*(1.0-smoothstep(0.62,1.0,UV.y));
	float drift=veil_noise(UV*vec2(4.0,2.5)+vec2(magic_time*0.035,-magic_time*0.022));
	float filaments=veil_noise(UV*vec2(13.0,2.0)-vec2(magic_time*0.018,0.0));
	float mist=(0.35+drift*0.65)*vertical*0.25;
	float shaft=(0.20+filaments*0.80)*vertical*0.13;
	ALBEDO=veil_tint.rgb;
	ALPHA=edges*mix(mist,shaft,veil_kind)*veil_tint.a;
}
