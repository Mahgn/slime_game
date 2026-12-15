shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform float wind;
uniform vec3 hero = vec3(0.,-100.,0.);
varying vec3 tint;
varying float strength;

void vertex() {
	// Motes move in the same paused time as the growth bands inside the stone.
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 root = (MODEL_MATRIX*vec4(UV2.x,0.,UV2.y,1.)).xyz;
	float near_hero = 1.-smoothstep(1.45,4.6,length(hero-root));
	float seed = COLOR.r;
	float t = wind*(.13+.095*COLOR.b)+seed*13.7;
	float age = fract(t);
	float pulse = sin(3.14159*age);
	p += vec3(.19*sin(t*4.8),age*(.57+COLOR.a*.86),.19*cos(t*4.6));
	float shimmer = pow(max(0.,sin(t*12.7)),6.);
	float size = (.065+COLOR.b*.078)*(.80+shimmer*.66+near_hero*.28);
	vec4 v = VIEW_MATRIX*vec4(p,1.);
	v.xy += UV*size;
	POSITION = PROJECTION_MATRIX*v;
	tint = mix(vec3(.32,.92,1.),vec3(.95,.60,1.),COLOR.g);
	strength = pulse*pulse*(.29+near_hero*.58+shimmer*.61);
}

void fragment() {
	vec2 d = abs(UV);
	float halo = pow(max(0.,1.-length(d)),3.);
	float gleam = max(0.,1.-(d.x*1.63+d.y+14.*d.x*d.y));
	ALBEDO = tint+vec3(.32*gleam);
	ALPHA = strength*(halo*.49+gleam);
}
