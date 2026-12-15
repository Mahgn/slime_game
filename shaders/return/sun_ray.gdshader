shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float span = 1.0;
uniform float age;
uniform bool open_end;
varying vec2 beam;

void vertex() {
	// Face the camera across the beam while retaining both world-space anchors.
	vec3 side = normalize(cross(MODELVIEW_MATRIX[1].xyz, vec3(0., 0., 1.)));
	MODELVIEW_MATRIX[0] = vec4(side, 0.);
	beam = vec2(VERTEX.x, (VERTEX.y + 0.5) * span);
}

void fragment() {
	float across = abs(beam.x);
	float left = span - beam.y;
	float fade = open_end ? smoothstep(0.06, 0.86, left) : 1.0;
	float offset = beam.y - mod(age * 3.6, span);
	float surge = exp(-12.0 * offset * offset);
	float focus = open_end ? 0.0 : exp(-28.0 * left * left);
	focus += exp(-28.0 * beam.y * beam.y);
	float width = (0.023 + 0.011 * surge + 0.014 * focus) * fade;
	float aa = max(fwidth(beam.x) * 0.62, 0.003);
	float core = 1.0 - smoothstep(width - aa, width + aa, across);
	float wing = exp(-across * across * 280.0);
	float halo = exp(-across * across * 55.0);
	float spark = exp(-abs(offset) * 24.0 - across * 13.0);
	float glint = min(1.0, core + spark);
	vec3 gold = mix(vec3(1., 0.45, 0.08), vec3(1., 0.79, 0.24), wing);
	ALBEDO = mix(gold, vec3(1., 0.985, 0.79), glint);
	ALPHA = fade * min(1., glint + wing * 0.52 + halo * (0.22 + 0.23 * (focus + surge)));
}
