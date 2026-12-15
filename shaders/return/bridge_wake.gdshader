shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

// A short wake of luminous pollen. It moves only with the simulated lift.
uniform float seed_phase;
uniform float progress;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float phase = seed_phase + progress * 4.0;
	float glow = pow(max(0.0, 1.0 - length(p * vec2(0.98, 1.45))), 2.2);
	float pollen = 0.0;
	for (int i = 0; i < 9; i++) {
		float offset = float(i) * 2.39 + seed_phase;
		float y = fract(offset * 0.59 + progress * (0.55 + 0.16 * sin(offset)));
		vec2 center = vec2(sin(offset + sin(phase + offset) * 0.34) * 0.84, 0.88 - y * 1.76);
		float d = length((p - center) * vec2(1.0, 0.66 + progress * 0.92));
		pollen += (1.0 - smoothstep(0.003, 0.024, d) + 0.38 * pow(max(0.0, 1.0 - d * 8.0), 3.0)) * sin(y * 3.14159);
	}
	ALBEDO = vec3(1.0, 0.72, 0.31) * pollen + vec3(0.52, 0.88, 0.78) * glow * 0.42;
	ALPHA = smoothstep(0.06, 0.33, progress) * (1.0 - smoothstep(0.72, 1.0, progress));
}
