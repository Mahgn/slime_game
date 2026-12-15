shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 hue : source_color;
uniform float phase;
uniform float chord;

// Stray light breaking on the stone under each crystal. The game clock
// stops on pause. A shared phase makes a matched pair breathe together.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float ribs = sin(a*5.0 + sin(3.0*a) + 0.48*sin(phase*1.6));
	float ray = pow(max(ribs, 0.0), 8.0);
	float taper = 1.0 - smoothstep(0.13, 0.93, d);
	float pulse = 0.5 + 0.5*sin(phase*3.2 - d*6.0);
	float shard = ray*taper*(0.18 + 0.50*pulse + 0.48*chord);
	ALBEDO = hue.rgb;
	ALPHA = hue.a * (0.48*taper*taper + shard);
}
